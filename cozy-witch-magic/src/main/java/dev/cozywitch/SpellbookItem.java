package dev.cozywitch;

import java.util.function.Consumer;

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

import dev.cozywitch.spell.GraspingHand;
import dev.cozywitch.spell.Spell;

/**
 * Right-click: cast the open spell (or grab / let go with an active Grasping Hand).
 * Sneak + right-click: open the spell list.
 */
public class SpellbookItem extends Item {
	/** Set by the client entrypoint; opens the spell list screen. Does nothing on a dedicated server. */
	public static Consumer<InteractionHand> openSpellMenu = hand -> { };

	public SpellbookItem(Properties properties) {
		super(properties);
	}

	public static Spell getSpell(ItemStack stack) {
		int index = stack.getOrDefault(CozyWitch.SELECTED_SPELL, 0);
		Spell[] spells = Spell.values();
		return spells[Math.floorMod(index, spells.length)];
	}

	public static boolean isHolding(Player player) {
		return player.getMainHandItem().getItem() instanceof SpellbookItem || player.getOffhandItem().getItem() instanceof SpellbookItem;
	}

	public static ItemStack heldBook(Player player) {
		return player.getMainHandItem().getItem() instanceof SpellbookItem ? player.getMainHandItem() : player.getOffhandItem();
	}

	@Override
	public boolean isFoil(ItemStack stack) {
		return true;
	}

	@Override
	public InteractionResult use(Level level, Player player, InteractionHand hand) {
		ItemStack stack = player.getItemInHand(hand);

		if (player.isShiftKeyDown()) {
			if (level.isClientSide()) {
				openSpellMenu.accept(hand);
			} else {
				level.playSound(null, player.blockPosition(), SoundEvents.BOOK_PAGE_TURN, SoundSource.PLAYERS, 1.0F, 1.0F);
			}
			return InteractionResult.SUCCESS;
		}

		if (!(level instanceof ServerLevel serverLevel) || !(player instanceof ServerPlayer serverPlayer)) {
			return InteractionResult.SUCCESS;
		}

		// A Grasping Hand that is already out takes over the click: grab, toss or dismiss.
		if (GraspingHand.handleRecast(serverPlayer)) {
			player.getCooldowns().addCooldown(stack, 8);
			return InteractionResult.SUCCESS;
		}

		Spell spell = getSpell(stack);
		if (spell.cast(serverLevel, serverPlayer)) {
			dev.cozywitch.spell.SpellFx.flourish(serverLevel, serverPlayer, spell);
			player.getCooldowns().addCooldown(stack, spell.cooldownTicks());
			level.playSound(null, player.blockPosition(), SoundEvents.AMETHYST_BLOCK_CHIME, SoundSource.PLAYERS, 1.0F, 1.2F);
			player.sendOverlayMessage(spell.displayName().withStyle(ChatFormatting.LIGHT_PURPLE));
		}
		return InteractionResult.SUCCESS;
	}

	/** Server side: the player picked a spell from the menu. */
	static void select(ServerPlayer player, int index) {
		if (index < 0 || index >= Spell.values().length || !isHolding(player)) {
			return;
		}
		ItemStack stack = heldBook(player);
		stack.set(CozyWitch.SELECTED_SPELL, index);
		Spell spell = Spell.values()[index];
		player.level().playSound(null, player.blockPosition(), SoundEvents.BOOK_PAGE_TURN, SoundSource.PLAYERS, 1.0F, 1.1F);
		player.sendOverlayMessage(Component.translatable("spell.cozywitch.selected", spell.displayName()).withStyle(ChatFormatting.LIGHT_PURPLE));
	}
}
