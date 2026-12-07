package dev.cozywitch.client;

import net.minecraft.ChatFormatting;
import net.minecraft.client.gui.GuiGraphicsExtractor;
import net.minecraft.client.gui.components.Button;
import net.minecraft.client.gui.components.Tooltip;
import net.minecraft.client.gui.screens.Screen;
import net.minecraft.network.chat.Component;
import net.minecraft.world.InteractionHand;
import net.minecraft.world.item.ItemStack;

import net.fabricmc.fabric.api.client.networking.v1.ClientPlayNetworking;

import dev.cozywitch.SelectSpellPayload;
import dev.cozywitch.SpellbookItem;
import dev.cozywitch.spell.Spell;

/** The spell list: a page of big, tappable spell buttons (made for touch screens). */
public class SpellListScreen extends Screen {
	private final InteractionHand hand;
	private int openTicks;

	public SpellListScreen(InteractionHand hand) {
		super(Component.translatable("screen.cozywitch.spell_list"));
		this.hand = hand;
	}

	@Override
	protected void init() {
		Spell current = currentSpell();
		Spell[] spells = Spell.values();
		int columns = 2;
		int buttonWidth = 150;
		int buttonHeight = 24;
		int gap = 6;
		int rows = (spells.length + columns - 1) / columns;
		int totalWidth = columns * buttonWidth + (columns - 1) * gap;
		int left = (this.width - totalWidth) / 2;
		int top = Math.max(40, (this.height - rows * (buttonHeight + gap)) / 2);

		for (int i = 0; i < spells.length; i++) {
			Spell spell = spells[i];
			int col = i % columns;
			int row = i / columns;
			Component label = spell == current
					? Component.literal("✦ ").append(spell.displayName()).append(" ✦").withStyle(ChatFormatting.LIGHT_PURPLE)
					: spell.displayName();
			Button button = Button.builder(label, b -> pick(spell))
					.pos(left + col * (buttonWidth + gap), top + row * (buttonHeight + gap))
					.size(buttonWidth, buttonHeight)
					.tooltip(Tooltip.create(spell.description()))
					.build();
			this.addRenderableWidget(button);
		}

		this.addRenderableWidget(Button.builder(Component.translatable("gui.done"), b -> this.onClose())
				.pos(this.width / 2 - 60, top + rows * (buttonHeight + gap) + 10)
				.size(120, 20)
				.build());
	}

	private Spell currentSpell() {
		if (this.minecraft != null && this.minecraft.player != null) {
			ItemStack stack = this.minecraft.player.getItemInHand(hand);
			if (stack.getItem() instanceof SpellbookItem) {
				return SpellbookItem.getSpell(stack);
			}
		}
		return null;
	}

	private void pick(Spell spell) {
		ClientPlayNetworking.send(new SelectSpellPayload(spell.ordinal()));
		this.onClose();
	}

	@Override
	public void tick() {
		super.tick();
		openTicks++;
	}

	@Override
	public void extractRenderState(GuiGraphicsExtractor graphics, int mouseX, int mouseY, float delta) {
		super.extractRenderState(graphics, mouseX, mouseY, delta);
		// A gently pulsing title in lavender.
		float pulse = 0.5F + 0.5F * (float) Math.sin((openTicks + delta) * 0.15F);
		int glow = 0xFF000000 | (lerp(0xB5, 0xFF, pulse) << 16) | (lerp(0x8C, 0xD9, pulse) << 8) | 0xFF;
		graphics.centeredText(this.font, this.title, this.width / 2, 18, glow);
		graphics.centeredText(this.font, Component.translatable("screen.cozywitch.spell_list.hint"), this.width / 2, 30, 0xFFBBAADD);
	}

	private static int lerp(int a, int b, float t) {
		return (int) (a + (b - a) * t);
	}

	@Override
	public boolean isPauseScreen() {
		return false;
	}
}
