package dev.cozywitch.client;

import net.minecraft.client.Minecraft;

import net.fabricmc.api.ClientModInitializer;

import dev.cozywitch.SpellbookItem;

public class CozyWitchClient implements ClientModInitializer {
	@Override
	public void onInitializeClient() {
		SpellbookItem.openSpellMenu = hand -> {
			Minecraft client = Minecraft.getInstance();
			client.execute(() -> client.gui.setScreen(new SpellListScreen(hand)));
		};
	}
}
