package dev.cozywitch.spell;

import java.util.HashMap;
import java.util.Map;
import java.util.UUID;

import net.minecraft.core.particles.ParticleTypes;
import net.minecraft.server.MinecraftServer;
import net.minecraft.server.level.ServerLevel;
import net.minecraft.server.level.ServerPlayer;
import net.minecraft.sounds.SoundEvents;
import net.minecraft.sounds.SoundSource;
import net.minecraft.world.entity.Entity;
import net.minecraft.world.phys.Vec3;

import dev.cozywitch.SpellbookItem;

/**
 * The spellbook's ambient animations while you hold it:
 * idle (glyphs orbit you), walking (sparkling footsteps),
 * running (a streaming comet trail) and attacking (a rune burst on hit).
 */
public final class Auras {
	private static final Map<UUID, Vec3> LAST_POS = new HashMap<>();

	private Auras() {
	}

	public static void tick(MinecraftServer server) {
		for (ServerPlayer player : server.getPlayerList().getPlayers()) {
			Vec3 now = player.position();
			Vec3 before = LAST_POS.put(player.getUUID(), now);
			if (!SpellbookItem.isHolding(player) || player.isSpectator() || before == null) {
				continue;
			}
			ServerLevel level = (ServerLevel) player.level();
			double dx = now.x - before.x;
			double dz = now.z - before.z;
			double speed = Math.sqrt(dx * dx + dz * dz);
			int color = SpellbookItem.getSpell(SpellbookItem.heldBook(player)).color();
			long t = level.getGameTime();

			if (player.isSprinting() && speed > 0.15) {
				running(level, player, color, t);
			} else if (speed > 0.03) {
				walking(level, player, color, t);
			} else {
				idle(level, player, color, t);
			}
		}
	}

	private static void idle(ServerLevel level, ServerPlayer player, int color, long t) {
		if (t % 2 != 0) {
			return;
		}
		// Two glyphs slowly orbit at chest height, bobbing out of phase.
		Vec3 c = player.position().add(0, 1.1, 0);
		for (int k = 0; k < 2; k++) {
			double a = t * 0.09 + k * Math.PI;
			double y = Math.sin(t * 0.1 + k * Math.PI) * 0.25;
			Fx.at(level, Fx.dust(color, 0.7F), c.add(Math.cos(a) * 0.9, y, Math.sin(a) * 0.9));
		}
		if (t % 16 == 0) {
			Vec3 book = player.getEyePosition().add(player.getLookAngle().scale(0.6)).add(0, -0.5, 0);
			level.sendParticles(ParticleTypes.ENCHANT, book.x, book.y + 0.6, book.z, 4, 0.3, 0.2, 0.3, 0.4);
		}
		if (t % 40 == 0) {
			Fx.at(level, ParticleTypes.WITCH, c.add(0, 1.0, 0));
		}
	}

	private static void walking(ServerLevel level, ServerPlayer player, int color, long t) {
		if (t % 4 == 0) {
			// Sparkling footsteps, alternating left and right.
			Vec3 side = Vec3.directionFromRotation(0.0F, player.getYRot() + ((t / 4) % 2 == 0 ? 90.0F : -90.0F)).scale(0.2);
			Vec3 foot = player.position().add(side).add(0, 0.05, 0);
			level.sendParticles(Fx.dust(color, 0.9F), foot.x, foot.y, foot.z, 3, 0.08, 0.0, 0.08, 0.0);
		}
		if (t % 10 == 0) {
			Fx.at(level, ParticleTypes.ENCHANT, player.position().add(0, 1.4, 0));
		}
	}

	private static void running(ServerLevel level, ServerPlayer player, int color, long t) {
		// A comet trail streaming out behind you, with a twisting double ribbon.
		Vec3 back = Vec3.directionFromRotation(0.0F, player.getYRot()).scale(-0.7);
		Vec3 base = player.position().add(back).add(0, 0.9, 0);
		double a = t * 0.6;
		Vec3 side = Vec3.directionFromRotation(0.0F, player.getYRot() + 90.0F);
		Fx.at(level, Fx.dust(color, 1.3F), base.add(side.scale(Math.cos(a) * 0.35)).add(0, Math.sin(a) * 0.35, 0));
		Fx.at(level, Fx.dust(Fx.blend(color, 0xFFFFFF, 0.5F), 1.0F), base.add(side.scale(-Math.cos(a) * 0.35)).add(0, -Math.sin(a) * 0.35, 0));
		if (t % 3 == 0) {
			level.sendParticles(ParticleTypes.END_ROD, base.x, base.y, base.z, 1, 0.1, 0.1, 0.1, 0.01);
		}
	}

	/** Called when a witch hits something while holding the book. */
	public static void attack(ServerLevel level, ServerPlayer player, Entity target) {
		int color = SpellbookItem.getSpell(SpellbookItem.heldBook(player)).color();
		Vec3 hit = target.position().add(0, target.getBbHeight() * 0.6, 0);
		Fx.burst(level, ParticleTypes.WITCH, hit, 16, 0.3, 0.1);
		Fx.burst(level, ParticleTypes.ENCHANTED_HIT, hit, 10, 0.3, 0.2);
		Fx.ring(level, Fx.dust(color, 1.2F), hit, 0.8, 18, level.getGameTime() * 0.3);
		Fx.line(level, Fx.dust(color, 0.8F), player.getEyePosition().add(0, -0.4, 0), hit, 10);
		level.playSound(null, target.blockPosition(), SoundEvents.AMETHYST_BLOCK_HIT, SoundSource.PLAYERS, 1.0F, 1.3F);
	}

	public static void forget(ServerPlayer player) {
		LAST_POS.remove(player.getUUID());
	}
}
