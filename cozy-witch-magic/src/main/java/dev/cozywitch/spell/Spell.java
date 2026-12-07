package dev.cozywitch.spell;

import net.minecraft.network.chat.Component;
import net.minecraft.network.chat.MutableComponent;
import net.minecraft.server.level.ServerLevel;
import net.minecraft.server.level.ServerPlayer;

public enum Spell {
	RAIN_CIRCLE("rain_circle", 100) {
		@Override
		public boolean cast(ServerLevel level, ServerPlayer player) {
			return Spells.rainCircle(level, player);
		}
	},
	FIRE_WALL("fire_wall", 80) {
		@Override
		public boolean cast(ServerLevel level, ServerPlayer player) {
			return Spells.fireWall(level, player);
		}
	},
	BLOOM("bloom", 60) {
		@Override
		public boolean cast(ServerLevel level, ServerPlayer player) {
			return Spells.bloom(level, player);
		}
	},
	GUST("gust", 40) {
		@Override
		public boolean cast(ServerLevel level, ServerPlayer player) {
			return Spells.gust(level, player);
		}
	},
	FEATHERSTEP("featherstep", 30) {
		@Override
		public boolean cast(ServerLevel level, ServerPlayer player) {
			return Spells.featherstep(level, player);
		}
	},
	FAMILIAR("familiar", 1200) {
		@Override
		public boolean cast(ServerLevel level, ServerPlayer player) {
			return Spells.familiar(level, player);
		}
	};

	private final String key;
	private final int cooldownTicks;

	Spell(String key, int cooldownTicks) {
		this.key = key;
		this.cooldownTicks = cooldownTicks;
	}

	/** @return true if the spell went off (and the book should rest). */
	public abstract boolean cast(ServerLevel level, ServerPlayer player);

	public int cooldownTicks() {
		return cooldownTicks;
	}

	public MutableComponent displayName() {
		return Component.translatable("spell.cozywitch." + key);
	}
}
