package dev.cozywitch.spell;

import java.util.ArrayList;
import java.util.List;

import net.minecraft.core.BlockPos;
import net.minecraft.core.Direction;
import net.minecraft.core.particles.ParticleTypes;
import net.minecraft.server.level.ServerLevel;
import net.minecraft.server.level.ServerPlayer;
import net.minecraft.sounds.SoundEvents;
import net.minecraft.sounds.SoundSource;
import net.minecraft.util.RandomSource;
import net.minecraft.world.effect.MobEffectInstance;
import net.minecraft.world.effect.MobEffects;
import net.minecraft.world.entity.Entity;
import net.minecraft.world.entity.EntitySpawnReason;
import net.minecraft.world.entity.EntityTypes;
import net.minecraft.world.entity.LivingEntity;
import net.minecraft.world.level.block.BaseFireBlock;
import net.minecraft.world.level.block.BonemealableBlock;
import net.minecraft.world.level.block.CropBlock;
import net.minecraft.world.level.block.Blocks;
import net.minecraft.world.level.block.state.properties.BlockStateProperties;
import net.minecraft.world.level.block.GrassBlock;
import net.minecraft.world.level.block.SaplingBlock;
import net.minecraft.world.level.block.state.BlockState;
import net.minecraft.world.phys.AABB;
import net.minecraft.world.phys.BlockHitResult;
import net.minecraft.world.phys.HitResult;
import net.minecraft.world.phys.Vec3;

/** The spells themselves. Everything here runs on the server. */
final class Spells {
	private Spells() {
	}

	// ------------------------------------------------------------------
	// Rain Circle: a little rain cloud over where you look. Puts out fires,
	// waters farmland, nudges crops to grow, and annoys endermen and blazes.
	// ------------------------------------------------------------------

	static boolean rainCircle(ServerLevel level, ServerPlayer player) {
		BlockPos center = targetGround(level, player, 24.0);
		SpellEffects.add(new RainCircle(level, center, 5, 140));
		level.playSound(null, center, SoundEvents.WEATHER_RAIN, SoundSource.WEATHER, 1.0F, 1.0F);
		return true;
	}

	private static final class RainCircle implements SpellEffects.Lingering {
		private final ServerLevel level;
		private final BlockPos center;
		private final int radius;
		private final int duration;
		private int age;

		RainCircle(ServerLevel level, BlockPos center, int radius, int duration) {
			this.level = level;
			this.center = center;
			this.radius = radius;
			this.duration = duration;
		}

		@Override
		public boolean tick() {
			RandomSource random = level.getRandom();
			double cx = center.getX() + 0.5;
			double cz = center.getZ() + 0.5;
			double cloudY = center.getY() + 6.0;

			// The cloud and the falling drops.
			for (int i = 0; i < 6; i++) {
				double[] p = randomInCircle(random, radius);
				level.sendParticles(ParticleTypes.CLOUD, cx + p[0], cloudY + random.nextDouble() * 0.5, cz + p[1], 1, 0.0, 0.0, 0.0, 0.0);
			}
			for (int i = 0; i < 18; i++) {
				double[] p = randomInCircle(random, radius);
				level.sendParticles(ParticleTypes.FALLING_WATER, cx + p[0], cloudY - 0.5, cz + p[1], 1, 0.0, 0.0, 0.0, 0.0);
			}
			if (age % 3 == 0) {
				for (int i = 0; i < 8; i++) {
					double[] p = randomInCircle(random, radius);
					level.sendParticles(ParticleTypes.SPLASH, cx + p[0], center.getY() + 0.1, cz + p[1], 2, 0.1, 0.0, 0.1, 0.0);
				}
			}

			if (age % 20 == 0) {
				level.playSound(null, center, SoundEvents.WEATHER_RAIN, SoundSource.WEATHER, 0.8F, 1.0F);
				waterTheGround(random);
				soakEntities();
			}

			age++;
			return age >= duration;
		}

		private void waterTheGround(RandomSource random) {
			for (int dx = -radius; dx <= radius; dx++) {
				for (int dz = -radius; dz <= radius; dz++) {
					if (dx * dx + dz * dz > radius * radius) {
						continue;
					}
					for (int dy = -3; dy <= 3; dy++) {
						BlockPos pos = center.offset(dx, dy, dz);
						BlockState state = level.getBlockState(pos);
						if (state.getBlock() instanceof BaseFireBlock) {
							level.removeBlock(pos, false);
						} else if (state.is(Blocks.FARMLAND)) {
							level.setBlock(pos, state.setValue(BlockStateProperties.MOISTURE, 7), 2);
						} else if (state.getBlock() instanceof CropBlock crop
								&& crop.isValidBonemealTarget(level, pos, state)
								&& random.nextFloat() < 0.12F) {
							crop.performBonemeal(level, random, pos, state);
						}
					}
				}
			}
		}

		private void soakEntities() {
			AABB area = new AABB(center).inflate(radius, 6.0, radius);
			for (Entity entity : level.getEntitiesOfClass(Entity.class, area)) {
				if (entity.isOnFire()) {
					entity.clearFire();
				}
				if (entity.getType() == EntityTypes.ENDERMAN || entity.getType() == EntityTypes.BLAZE) {
					entity.hurtServer(level, level.damageSources().drown(), 1.0F);
				}
			}
		}
	}

	// ------------------------------------------------------------------
	// Fire Wall: a line of fire races out in front of you, then dies down.
	// ------------------------------------------------------------------

	static boolean fireWall(ServerLevel level, ServerPlayer player) {
		Vec3 look = player.getLookAngle();
		Vec3 dir = new Vec3(look.x, 0.0, look.z);
		if (dir.lengthSqr() < 1.0E-4) {
			dir = Vec3.directionFromRotation(0.0F, player.getYRot());
		}
		dir = dir.normalize();
		level.playSound(null, player.blockPosition(), SoundEvents.FIRECHARGE_USE, SoundSource.PLAYERS, 1.0F, 0.9F);
		SpellEffects.add(new FireWall(level, player.position(), dir, 12, 160));
		return true;
	}

	private static final class FireWall implements SpellEffects.Lingering {
		private final ServerLevel level;
		private final Vec3 origin;
		private final Vec3 dir;
		private final int length;
		private final int burnTicks;
		private final List<BlockPos> placed = new ArrayList<>();
		private int step = 2;
		private int burnAge;

		FireWall(ServerLevel level, Vec3 origin, Vec3 dir, int length, int burnTicks) {
			this.level = level;
			this.origin = origin;
			this.dir = dir;
			this.length = length;
			this.burnTicks = burnTicks;
		}

		@Override
		public boolean tick() {
			// Grow by one block per tick so the flames visibly race forward.
			if (step <= length) {
				Vec3 p = origin.add(dir.scale(step));
				BlockPos ground = findOpenGround(level, BlockPos.containing(p));
				if (ground != null) {
					level.setBlock(ground, BaseFireBlock.getState(level, ground), 3);
					placed.add(ground);
					level.sendParticles(ParticleTypes.FLAME, ground.getX() + 0.5, ground.getY() + 0.5, ground.getZ() + 0.5, 10, 0.3, 0.6, 0.3, 0.02);
				}
				step++;
				return false;
			}

			burnAge++;
			if (burnAge % 10 == 0) {
				for (BlockPos pos : placed) {
					level.sendParticles(ParticleTypes.FLAME, pos.getX() + 0.5, pos.getY() + 1.2, pos.getZ() + 0.5, 2, 0.2, 0.4, 0.2, 0.01);
				}
			}
			if (burnAge < burnTicks) {
				return false;
			}

			// Let the wall die down: remove only the fire we placed.
			for (BlockPos pos : placed) {
				if (level.getBlockState(pos).getBlock() instanceof BaseFireBlock) {
					level.removeBlock(pos, false);
					level.sendParticles(ParticleTypes.SMOKE, pos.getX() + 0.5, pos.getY() + 0.3, pos.getZ() + 0.5, 4, 0.2, 0.2, 0.2, 0.01);
				}
			}
			return true;
		}
	}

	// ------------------------------------------------------------------
	// Bloom: the garden around you grows a little, and you feel better.
	// ------------------------------------------------------------------

	static boolean bloom(ServerLevel level, ServerPlayer player) {
		RandomSource random = level.getRandom();
		BlockPos center = player.blockPosition();
		int radius = 5;
		for (int dx = -radius; dx <= radius; dx++) {
			for (int dz = -radius; dz <= radius; dz++) {
				if (dx * dx + dz * dz > radius * radius) {
					continue;
				}
				for (int dy = -2; dy <= 2; dy++) {
					BlockPos pos = center.offset(dx, dy, dz);
					BlockState state = level.getBlockState(pos);
					if (!(state.getBlock() instanceof BonemealableBlock plant) || !plant.isValidBonemealTarget(level, pos, state)) {
						continue;
					}
					// Grass sprouts flowers far and wide, so only nudge a few patches.
					float chance = state.getBlock() instanceof GrassBlock ? 0.03F
							: (state.getBlock() instanceof CropBlock || state.getBlock() instanceof SaplingBlock) ? 0.7F
							: 0.3F;
					if (random.nextFloat() < chance) {
						plant.performBonemeal(level, random, pos, state);
						level.sendParticles(ParticleTypes.HAPPY_VILLAGER, pos.getX() + 0.5, pos.getY() + 0.8, pos.getZ() + 0.5, 6, 0.3, 0.3, 0.3, 0.0);
					}
				}
			}
		}
		level.sendParticles(ParticleTypes.HAPPY_VILLAGER, player.getX(), player.getY() + 1.0, player.getZ(), 30, radius / 2.0, 0.5, radius / 2.0, 0.0);
		level.playSound(null, center, SoundEvents.BONE_MEAL_USE, SoundSource.PLAYERS, 1.0F, 1.0F);
		player.heal(4.0F);
		return true;
	}

	// ------------------------------------------------------------------
	// Gust: a puff of wind pushes every creature around you away.
	// ------------------------------------------------------------------

	static boolean gust(ServerLevel level, ServerPlayer player) {
		AABB area = player.getBoundingBox().inflate(6.0);
		for (LivingEntity entity : level.getEntitiesOfClass(LivingEntity.class, area, e -> e != player && e.isAlive())) {
			Vec3 away = entity.position().subtract(player.position());
			away = new Vec3(away.x, 0.0, away.z);
			if (away.lengthSqr() < 1.0E-4) {
				away = player.getLookAngle();
			}
			away = away.normalize();
			entity.push(away.x * 1.6, 0.6, away.z * 1.6);
			entity.hurtMarked = true;
		}
		for (int i = 0; i < 24; i++) {
			double angle = Math.PI * 2.0 * i / 24.0;
			level.sendParticles(ParticleTypes.POOF, player.getX() + Math.cos(angle) * 1.5, player.getY() + 0.5, player.getZ() + Math.sin(angle) * 1.5, 1, 0.0, 0.0, 0.0, 0.05);
		}
		level.playSound(null, player.blockPosition(), SoundEvents.PHANTOM_FLAP, SoundSource.PLAYERS, 1.2F, 0.8F);
		return true;
	}

	// ------------------------------------------------------------------
	// Featherstep: hop forward on the wind and drift down softly.
	// ------------------------------------------------------------------

	static boolean featherstep(ServerLevel level, ServerPlayer player) {
		Vec3 look = player.getLookAngle();
		player.setDeltaMovement(look.x * 1.4, Math.max(0.55, look.y + 0.35), look.z * 1.4);
		player.hurtMarked = true;
		player.addEffect(new MobEffectInstance(MobEffects.SLOW_FALLING, 100, 0));
		level.sendParticles(ParticleTypes.CLOUD, player.getX(), player.getY() + 0.1, player.getZ(), 15, 0.4, 0.1, 0.4, 0.02);
		level.playSound(null, player.blockPosition(), SoundEvents.PHANTOM_FLAP, SoundSource.PLAYERS, 0.8F, 1.4F);
		return true;
	}

	// ------------------------------------------------------------------
	// Call Familiar: a friendly cat appears, already tamed to you.
	// ------------------------------------------------------------------

	static boolean familiar(ServerLevel level, ServerPlayer player) {
		var cat = EntityTypes.CAT.create(level, EntitySpawnReason.MOB_SUMMONED);
		if (cat == null) {
			return false;
		}
		Vec3 look = player.getLookAngle();
		cat.setPos(player.getX() + look.x * 1.5, player.getY(), player.getZ() + look.z * 1.5);
		cat.tame(player);
		level.addFreshEntity(cat);
		level.sendParticles(ParticleTypes.WITCH, cat.getX(), cat.getY() + 0.5, cat.getZ(), 30, 0.4, 0.4, 0.4, 0.05);
		level.playSound(null, cat.blockPosition(), SoundEvents.AMETHYST_BLOCK_CHIME, SoundSource.NEUTRAL, 1.0F, 1.5F);
		return true;
	}

	// ------------------------------------------------------------------
	// Helpers
	// ------------------------------------------------------------------

	/** The ground block the player is looking at (within range), or where they stand. */
	private static BlockPos targetGround(ServerLevel level, ServerPlayer player, double range) {
		HitResult hit = player.pick(range, 0.0F, false);
		if (hit.getType() == HitResult.Type.BLOCK && hit instanceof BlockHitResult blockHit) {
			return blockHit.getBlockPos().above();
		}
		return player.blockPosition();
	}

	/** Finds an empty spot sitting on solid ground near {@code around}, or null. */
	private static BlockPos findOpenGround(ServerLevel level, BlockPos around) {
		for (int dy = 2; dy >= -3; dy--) {
			BlockPos pos = around.above(dy);
			BlockPos below = pos.below();
			if (level.getBlockState(pos).isAir() && level.getBlockState(below).isFaceSturdy(level, below, Direction.UP)) {
				return pos;
			}
		}
		return null;
	}

	private static double[] randomInCircle(RandomSource random, int radius) {
		double r = radius * Math.sqrt(random.nextDouble());
		double angle = random.nextDouble() * Math.PI * 2.0;
		return new double[] {Math.cos(angle) * r, Math.sin(angle) * r};
	}
}
