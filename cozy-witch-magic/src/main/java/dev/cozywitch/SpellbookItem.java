package dev.cozywitch;

import net.minecraft.ChatFormatting;
import net.minecraft.network.chat.Component;
import net.minecraft.server.level.ServerLevel;
import net.minecraft.server.level.ServerPlayer;
import net.minecraft.sounds.SoundEvents;
import net.minecraft.sounds.SoundSource;
import net.minecraft.world.InteractionHand;
import net.minecraft.world.InteractionResult;
import net.minecraft.world.entity.player.Player;
import net.minecraft.world.item.Item;
import net.minecraft.world.item.ItemStack;
import net.minecraft.world.level.Level;

import dev.cozywitch.spell.Spell;

/**
 * Right-click: cast the open spell.
 * Sneak + right-click: turn the page to the next spell.
 */
public class SpellbookItem extends Item {
	public SpellbookItem(Properties properties) {
		super(properties);
	}

	public static Spell getSpell(ItemStack stack) {
		int index = stack.getOrDefault(CozyWitch.SELECTED_SPELL, 0);
		Spell[] spells = Spell.values();
		return spells[Math.floorMod(index, spells.length)];
	}

	@Override
	public boolean isFoil(ItemStack stack) {
		return true;
	}

	@Override
	public InteractionResult use(Level level, Player player, InteractionHand hand) {
		ItemStack stack = player.getItemInHand(hand);

		if (!(level instanceof ServerLevel serverLevel) || !(player instanceof ServerPlayer serverPlayer)) {
			return InteractionResult.SUCCESS;
		}

		if (player.isShiftKeyDown()) {
			Spell next = Spell.values()[(getSpell(stack).ordinal() + 1) % Spell.values().length];
			stack.set(CozyWitch.SELECTED_SPELL, next.ordinal());
			level.playSound(null, player.blockPosition(), SoundEvents.BOOK_PAGE_TURN, SoundSource.PLAYERS, 1.0F, 1.0F);
			player.sendOverlayMessage(Component.translatable("spell.cozywitch.selected", next.displayName()).withStyle(ChatFormatting.LIGHT_PURPLE));
			return InteractionResult.SUCCESS;
		}

		Spell spell = getSpell(stack);
		if (spell.cast(serverLevel, serverPlayer)) {
			player.getCooldowns().addCooldown(stack, spell.cooldownTicks());
			level.playSound(null, player.blockPosition(), SoundEvents.AMETHYST_BLOCK_CHIME, SoundSource.PLAYERS, 1.0F, 1.2F);
			player.sendOverlayMessage(spell.displayName().withStyle(ChatFormatting.LIGHT_PURPLE));
		}
		return InteractionResult.SUCCESS;
	}
}
