package dev.cozywitch.spell;

import net.minecraft.network.chat.Component;
import net.minecraft.network.chat.MutableComponent;
import net.minecraft.server.level.ServerLevel;
import net.minecraft.server.level.ServerPlayer;

public enum Spell {
	RAIN_CIRCLE("rain_circle", 100, Fx.RAIN_BLUE) {
		@Override
		public boolean cast(ServerLevel level, ServerPlayer player) {
			return Spells.rainCircle(level, player);
		}
	},
	FIRE_WALL("fire_wall", 80, Fx.EMBER) {
		@Override
		public boolean cast(ServerLevel level, ServerPlayer player) {
			return Spells.fireWall(level, player);
		}
	},
	BLOOM("bloom", 60, Fx.LEAF) {
		@Override
		public boolean cast(ServerLevel level, ServerPlayer player) {
			return Spells.bloom(level, player);
		}
	},
	GUST("gust", 40, Fx.WIND) {
		@Override
		public boolean cast(ServerLevel level, ServerPlayer player) {
			return Spells.gust(level, player);
		}
	},
	FEATHERSTEP("featherstep", 30, Fx.FEATHER) {
		@Override
		public boolean cast(ServerLevel level, ServerPlayer player) {
			return Spells.featherstep(level, player);
		}
	},
	FAMILIAR("familiar", 1200, Fx.VIOLET) {
		@Override
		public boolean cast(ServerLevel level, ServerPlayer player) {
			return Spells.familiar(level, player);
		}
	},
	GRASPING_HAND("grasping_hand", 20, Fx.LAVENDER) {
		@Override
		public boolean cast(ServerLevel level, ServerPlayer player) {
			return GraspingHand.summon(level, player);
		}
	};

	private final String key;
	private final int cooldownTicks;
	private final int color;

	Spell(String key, int cooldownTicks, int color) {
		this.key = key;
		this.cooldownTicks = cooldownTicks;
		this.color = color;
	}

	/** @return true if the spell went off (and the book should rest). */
	public abstract boolean cast(ServerLevel level, ServerPlayer player);

	public int cooldownTicks() {
		return cooldownTicks;
	}

	public int color() {
		return color;
	}

	public String key() {
		return key;
	}

	public MutableComponent displayName() {
		return Component.translatable("spell.cozywitch." + key);
	}

	public MutableComponent description() {
		return Component.translatable("spell.cozywitch." + key + ".desc");
	}
}
