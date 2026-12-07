package dev.cozywitch.spell;

import net.minecraft.server.level.ServerLevel;
import net.minecraft.server.level.ServerPlayer;

/** Public door to the shared cast animation. */
public final class SpellFx {
	private SpellFx() {
	}

	public static void flourish(ServerLevel level, ServerPlayer player, Spell spell) {
		Spells.castFlourish(level, player, spell.color());
	}
}
