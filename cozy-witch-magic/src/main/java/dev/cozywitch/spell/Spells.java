package dev.cozywitch.spell;

import java.util.ArrayList;
import java.util.List;

import net.minecraft.core.BlockPos;
import net.minecraft.core.Direction;
import net.minecraft.core.particles.DustParticleOptions;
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
import net.minecraft.world.level.block.Blocks;
import net.minecraft.world.level.block.BonemealableBlock;
import net.minecraft.world.level.block.CropBlock;
import net.minecraft.world.level.block.GrassBlock;
import net.minecraft.world.level.block.SaplingBlock;
import net.minecraft.world.level.block.state.BlockState;
import net.minecraft.world.level.block.state.properties.BlockStateProperties;
import net.minecraft.world.phys.AABB;
import net.minecraft.world.phys.BlockHitResult;
import net.minecraft.world.phys.HitResult;
import net.minecraft.world.phys.Vec3;

/** The spells themselves, with their animations. Everything here runs on the server. */
final class Spells {
	private Spells() {
	}

	// ------------------------------------------------------------------
	// Shared: a short flourish around the witch whenever a spell is cast.
	// ------------------------------------------------------------------

	static void castFlourish(ServerLevel level, ServerPlayer player, int color) {
		SpellEffects.add(new SpellEffects.Lingering() {
			private int age;

			@Override
			public boolean tick() {
				if (!player.isAlive()) {
					return true;
				}
				double t = age / 12.0;
				DustParticleOptions dust = Fx.dust(color, 1.0F);
				Fx.helix(level, dust, player.position(), 0.8 - t * 0.3, 2.2, t, 3);
				if (age == 0) {
					Fx.ring(level, Fx.dust(color, 1.3F), player.position().add(0, 0.1, 0), 1.2, 24, 0);
					Fx.burst(level, ParticleTypes.WITCH, player.position().add(0, 1.0, 0), 12, 0.5, 0.05);
				}
				if (age == 11) {
					Fx.burst(level, ParticleTypes.END_ROD, player.getEyePosition().add(player.getLookAngle()), 8, 0.15, 0.08);
				}
				return ++age >= 12;
			}
		});
	}

	// ------------------------------------------------------------------
	// Rain Circle: a rune circle glows, a cloud gathers, it rains, and a
	// little rainbow says goodbye. Puts out fires, waters farmland, helps
	// crops grow, and annoys endermen and blazes.
	// ------------------------------------------------------------------

	static boolean rainCircle(ServerLevel level, ServerPlayer player) {
		BlockPos center = targetGround(level, player, 24.0);
		SpellEffects.add(new RainCircle(level, center, 5));
		level.playSound(null, center, SoundEvents.AMETHYST_BLOCK_RESONATE, SoundSource.PLAYERS, 1.0F, 0.8F);
		return true;
	}

	private static final class RainCircle implements SpellEffects.Lingering {
		private static final int GATHER = 24;
		private static final int RAIN = 140;
		private static final int RAINBOW = 50;
		private static final int[] RAINBOW_COLORS = {0xFF4D4D, 0xFF9F40, 0xFFE45C, 0x6EE06A, 0x5EC8FF, 0x9B6BFF};

		private final ServerLevel level;
		private final BlockPos center;
		private final int radius;
		private int age;

		RainCircle(ServerLevel level, BlockPos center, int radius) {
			this.level = level;
			this.center = center;
			this.radius = radius;
		}

		@Override
		public boolean tick() {
			RandomSource random = level.getRandom();
			Vec3 ground = Vec3.atBottomCenterOf(center);
			double cloudY = center.getY() + 6.0;

			if (age < GATHER) {
				// Rune circle on the ground, mist spiralling up into a cloud.
				double t = age / (double) GATHER;
				if (age % 2 == 0) {
					Fx.magicCircle(level, ground, radius * Math.min(1.0, t * 1.6), Fx.RAIN_BLUE, age * 0.15);
				}
				for (int i = 0; i < 4; i++) {
					double a = age * 0.5 + i * Math.PI / 2;
					double r = radius * (1.0 - t * 0.6);
					level.sendParticles(ParticleTypes.CLOUD, ground.x + Math.cos(a) * r, ground.y + t * 6.0, ground.z + Math.sin(a) * r, 1, 0.0, 0.0, 0.0, 0.0);
				}
				if (age == GATHER - 1) {
					level.playSound(null, center, SoundEvents.WEATHER_RAIN, SoundSource.WEATHER, 1.0F, 1.0F);
				}
			} else if (age < GATHER + RAIN) {
				int rainAge = age - GATHER;
				// The cloud: dense, slowly swirling.
				for (int i = 0; i < 8; i++) {
					double[] p = randomInCircle(random, radius);
					level.sendParticles(ParticleTypes.CLOUD, ground.x + p[0], cloudY + random.nextDouble() * 0.6, ground.z + p[1], 1, 0.0, 0.0, 0.0, 0.0);
				}
				for (int i = 0; i < 20; i++) {
					double[] p = randomInCircle(random, radius);
					level.sendParticles(ParticleTypes.FALLING_WATER, ground.x + p[0], cloudY - 0.5, ground.z + p[1], 1, 0.0, 0.0, 0.0, 0.0);
				}
				if (rainAge % 3 == 0) {
					for (int i = 0; i < 10; i++) {
						double[] p = randomInCircle(random, radius);
						level.sendParticles(ParticleTypes.SPLASH, ground.x + p[0], ground.y + 0.1, ground.z + p[1], 3, 0.15, 0.0, 0.15, 0.0);
					}
					Fx.ring(level, Fx.dust(Fx.RAIN_BLUE, 0.7F), ground.add(0, 0.05, 0), radius, 30, rainAge * 0.05);
				}
				if (rainAge % 20 == 0) {
					level.playSound(null, center, SoundEvents.WEATHER_RAIN, SoundSource.WEATHER, 0.8F, 1.0F);
					waterTheGround(random);
					soakEntities();
				}
			} else {
				// A little rainbow arcs over the circle, then fades.
				if (age % 2 == 0) {
					for (int band = 0; band < RAINBOW_COLORS.length; band++) {
						double r = radius + 1.0 - band * 0.28;
						DustParticleOptions dust = Fx.dust(RAINBOW_COLORS[band], 1.2F);
						for (double a = 0; a <= Math.PI; a += 0.12) {
							Fx.at(level, dust, ground.add(Math.cos(a) * r, Math.sin(a) * r * 0.8, 0.0));
						}
					}
				}
				if (age == GATHER + RAIN) {
					level.playSound(null, center, SoundEvents.AMETHYST_BLOCK_CHIME, SoundSource.PLAYERS, 1.0F, 1.6F);
				}
			}

			age++;
			return age >= GATHER + RAIN + RAINBOW;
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
							level.sendParticles(ParticleTypes.SMOKE, pos.getX() + 0.5, pos.getY() + 0.3, pos.getZ() + 0.5, 6, 0.2, 0.2, 0.2, 0.02);
						} else if (state.is(Blocks.FARMLAND)) {
							level.setBlock(pos, state.setValue(BlockStateProperties.MOISTURE, 7), 2);
						} else if (state.getBlock() instanceof CropBlock crop
								&& crop.isValidBonemealTarget(level, pos, state)
								&& random.nextFloat() < 0.12F) {
							crop.performBonemeal(level, random, pos, state);
							level.sendParticles(ParticleTypes.HAPPY_VILLAGER, pos.getX() + 0.5, pos.getY() + 0.6, pos.getZ() + 0.5, 4, 0.25, 0.25, 0.25, 0.0);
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
	// Fire Wall: an ember circle flares at your feet, then a line of fire
	// races out, each block bursting up into a pillar of flame.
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
		private int charge;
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
			// A quick ember circle before the fire goes.
			if (charge < 8) {
				Fx.magicCircle(level, origin, 1.0 + charge * 0.15, Fx.EMBER, charge * 0.4);
				level.sendParticles(ParticleTypes.FLAME, origin.x, origin.y + 0.2, origin.z, 6, 0.6, 0.05, 0.6, 0.01);
				charge++;
				return false;
			}

			// Grow by one block per tick so the flames visibly race forward.
			if (step <= length) {
				Vec3 p = origin.add(dir.scale(step));
				BlockPos ground = findOpenGround(level, BlockPos.containing(p));
				if (ground != null) {
					level.setBlock(ground, BaseFireBlock.getState(level, ground), 3);
					placed.add(ground);
					double x = ground.getX() + 0.5;
					double y = ground.getY();
					double z = ground.getZ() + 0.5;
					level.sendParticles(ParticleTypes.FLAME, x, y + 1.2, z, 18, 0.25, 0.9, 0.25, 0.04);
					level.sendParticles(ParticleTypes.LAVA, x, y + 0.5, z, 2, 0.2, 0.2, 0.2, 0.0);
					level.sendParticles(Fx.dust(Fx.EMBER, 1.4F), x, y + 0.1, z, 6, 0.4, 0.05, 0.4, 0.0);
					if (step % 3 == 0) {
						level.playSound(null, ground, SoundEvents.BLAZE_SHOOT, SoundSource.PLAYERS, 0.5F, 1.2F);
					}
				}
				step++;
				return false;
			}

			burnAge++;
			if (burnAge % 4 == 0) {
				RandomSource random = level.getRandom();
				for (BlockPos pos : placed) {
					// Tall, flickering wall: flames rise well above the fire blocks.
					level.sendParticles(ParticleTypes.FLAME, pos.getX() + 0.5, pos.getY() + 1.4, pos.getZ() + 0.5, 3, 0.2, 0.7, 0.2, 0.02);
					if (random.nextInt(4) == 0) {
						level.sendParticles(ParticleTypes.SMALL_FLAME, pos.getX() + 0.5, pos.getY() + 2.4, pos.getZ() + 0.5, 2, 0.2, 0.2, 0.2, 0.01);
					}
				}
			}
			if (burnAge < burnTicks) {
				return false;
			}

			// Let the wall die down: remove only the fire we placed.
			for (BlockPos pos : placed) {
				if (level.getBlockState(pos).getBlock() instanceof BaseFireBlock) {
					level.removeBlock(pos, false);
					level.sendParticles(ParticleTypes.LARGE_SMOKE, pos.getX() + 0.5, pos.getY() + 0.4, pos.getZ() + 0.5, 3, 0.2, 0.3, 0.2, 0.01);
					level.sendParticles(ParticleTypes.WHITE_ASH, pos.getX() + 0.5, pos.getY() + 0.8, pos.getZ() + 0.5, 6, 0.3, 0.5, 0.3, 0.0);
				}
			}
			level.playSound(null, BlockPos.containing(origin), SoundEvents.FIRE_EXTINGUISH, SoundSource.PLAYERS, 0.6F, 1.0F);
			return true;
		}
	}

	// ------------------------------------------------------------------
	// Bloom: a green wave ripples out from your feet, and the garden it
	// passes over grows. Hearts float up and you heal a little.
	// ------------------------------------------------------------------

	static boolean bloom(ServerLevel level, ServerPlayer player) {
		SpellEffects.add(new BloomWave(level, player.blockPosition(), 6));
		level.sendParticles(ParticleTypes.HEART, player.getX(), player.getY() + 2.0, player.getZ(), 4, 0.4, 0.2, 0.4, 0.0);
		level.sendParticles(ParticleTypes.SPORE_BLOSSOM_AIR, player.getX(), player.getY() + 1.0, player.getZ(), 30, 1.5, 0.8, 1.5, 0.0);
		level.playSound(null, player.blockPosition(), SoundEvents.BONE_MEAL_USE, SoundSource.PLAYERS, 1.0F, 1.0F);
		player.heal(4.0F);
		return true;
	}

	private static final class BloomWave implements SpellEffects.Lingering {
		private final ServerLevel level;
		private final BlockPos center;
		private final int radius;
		private int age;

		BloomWave(ServerLevel level, BlockPos center, int radius) {
			this.level = level;
			this.center = center;
			this.radius = radius;
		}

		@Override
		public boolean tick() {
			int duration = radius * 3;
			double r = radius * (age + 1) / (double) duration;
			double rPrev = radius * age / (double) duration;
			Vec3 c = Vec3.atBottomCenterOf(center).add(0, 0.15, 0);
			Fx.ring(level, Fx.dust(Fx.LEAF, 1.2F), c, r, Math.max(12, (int) (r * 9)), age * 0.2);
			Fx.ring(level, ParticleTypes.HAPPY_VILLAGER, c.add(0, 0.3, 0), r, Math.max(6, (int) (r * 3)), -age * 0.2);

			RandomSource random = level.getRandom();
			int ri = (int) Math.ceil(r);
			for (int dx = -ri; dx <= ri; dx++) {
				for (int dz = -ri; dz <= ri; dz++) {
					double d = Math.sqrt(dx * dx + dz * dz);
					if (d > r || d <= rPrev) {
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
			return ++age >= duration;
		}
	}

	// ------------------------------------------------------------------
	// Gust: a ring of wind bursts outward and shoves creatures away.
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
			level.sendParticles(ParticleTypes.CLOUD, entity.getX(), entity.getY() + 0.5, entity.getZ(), 6, 0.3, 0.3, 0.3, 0.05);
		}
		Vec3 origin = player.position();
		level.sendParticles(ParticleTypes.SWEEP_ATTACK, origin.x, origin.y + 1.0, origin.z, 3, 0.8, 0.2, 0.8, 0.0);
		SpellEffects.add(new SpellEffects.Lingering() {
			private int age;

			@Override
			public boolean tick() {
				double r = 1.0 + age * 0.9;
				Fx.ring(level, ParticleTypes.CLOUD, origin.add(0, 0.3 + age * 0.05, 0), r, 28, age * 0.3);
				Fx.ring(level, Fx.dust(Fx.WIND, 1.0F), origin.add(0, 0.9, 0), r * 0.85, 20, -age * 0.3);
				return ++age >= 7;
			}
		});
		level.playSound(null, player.blockPosition(), SoundEvents.PHANTOM_FLAP, SoundSource.PLAYERS, 1.2F, 0.8F);
		return true;
	}

	// ------------------------------------------------------------------
	// Featherstep: hop forward on the wind, trailing a spiral of cloud.
	// ------------------------------------------------------------------

	static boolean featherstep(ServerLevel level, ServerPlayer player) {
		Vec3 look = player.getLookAngle();
		player.setDeltaMovement(look.x * 1.4, Math.max(0.55, look.y + 0.35), look.z * 1.4);
		player.hurtMarked = true;
		player.addEffect(new MobEffectInstance(MobEffects.SLOW_FALLING, 100, 0));
		Fx.ring(level, ParticleTypes.CLOUD, player.position().add(0, 0.1, 0), 1.0, 16, 0);
		level.playSound(null, player.blockPosition(), SoundEvents.PHANTOM_FLAP, SoundSource.PLAYERS, 0.8F, 1.4F);
		SpellEffects.add(new SpellEffects.Lingering() {
			private int age;

			@Override
			public boolean tick() {
				if (!player.isAlive()) {
					return true;
				}
				double a = age * 0.7;
				Vec3 p = player.position().add(0, 0.6, 0);
				Fx.at(level, ParticleTypes.CLOUD, p.add(Math.cos(a) * 0.7, 0, Math.sin(a) * 0.7));
				Fx.at(level, ParticleTypes.END_ROD, p.add(Math.cos(a + Math.PI) * 0.7, 0.3, Math.sin(a + Math.PI) * 0.7));
				Fx.at(level, Fx.dust(Fx.FEATHER, 0.9F), p.add(0, -0.4, 0));
				return ++age >= 30 || (age > 6 && player.onGround());
			}
		});
		return true;
	}

	// ------------------------------------------------------------------
	// Call Familiar: a summoning circle spins up, a violet helix rises,
	// and a friendly cat pops out, already tamed to you.
	// ------------------------------------------------------------------

	static boolean familiar(ServerLevel level, ServerPlayer player) {
		Vec3 look = player.getLookAngle();
		Vec3 spot = player.position().add(look.x * 2.0, 0.0, look.z * 2.0);
		level.playSound(null, BlockPos.containing(spot), SoundEvents.AMETHYST_BLOCK_RESONATE, SoundSource.PLAYERS, 1.0F, 0.6F);
		SpellEffects.add(new SpellEffects.Lingering() {
			private int age;

			@Override
			public boolean tick() {
				int summonAt = 30;
				if (age < summonAt) {
					double t = age / (double) summonAt;
					Fx.magicCircle(level, spot, 0.6 + t * 0.9, Fx.VIOLET, age * 0.25);
					Fx.helix(level, ParticleTypes.WITCH, spot, 0.5, 1.6, t, 2);
				} else {
					var cat = EntityTypes.CAT.create(level, EntitySpawnReason.MOB_SUMMONED);
					if (cat != null && player.isAlive()) {
						cat.setPos(spot.x, spot.y, spot.z);
						cat.tame(player);
						level.addFreshEntity(cat);
					}
					Fx.burst(level, ParticleTypes.POOF, spot.add(0, 0.5, 0), 20, 0.3, 0.05);
					Fx.burst(level, ParticleTypes.HEART, spot.add(0, 1.0, 0), 5, 0.4, 0.0);
					Fx.burst(level, Fx.dust(Fx.MOON, 1.4F), spot.add(0, 0.6, 0), 30, 0.6, 0.0);
					level.playSound(null, BlockPos.containing(spot), SoundEvents.AMETHYST_BLOCK_CHIME, SoundSource.NEUTRAL, 1.0F, 1.5F);
					return true;
				}
				age++;
				return false;
			}
		});
		return true;
	}

	// ------------------------------------------------------------------
	// Helpers
	// ------------------------------------------------------------------

	/** The ground block the player is looking at (within range), or where they stand. */
	static BlockPos targetGround(ServerLevel level, ServerPlayer player, double range) {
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
