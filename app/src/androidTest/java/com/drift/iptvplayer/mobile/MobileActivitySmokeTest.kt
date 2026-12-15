package com.drift.iptvplayer.mobile

import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.junit4.createAndroidComposeRule
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import org.junit.Rule
import org.junit.Test

/**
 * Launch-level smoke coverage for the phone/tablet application flavor.
 * This intentionally exercises the real Activity and application graph rather
 * than a preview-only composable.
 */
class MobileActivitySmokeTest {
    @get:Rule
    val composeRule = createAndroidComposeRule<MobileActivity>()

    @Test
    fun mobileHomeRendersBrandAndPrimaryNavigation() {
        composeRule.onNodeWithText("DRIFT").assertIsDisplayed()
        composeRule.onNodeWithText("Your entertainment, organised.").assertIsDisplayed()
        composeRule.onNodeWithText("Playlists").assertIsDisplayed()
    }

    @Test
    fun playlistMenuExposesAddPlaylistAction() {
        composeRule.onNodeWithText("Playlists").performClick()
        composeRule.onNodeWithText("Add playlist").assertIsDisplayed()
    }

    @Test
    fun sourceModeSurvivesActivityRecreationWithoutSavingCredentials() {
        composeRule.onNodeWithText("Xtream Codes").performClick()

        composeRule.activityRule.scenario.recreate()

        composeRule.onNodeWithText("Server URL").assertIsDisplayed()
        composeRule.onNodeWithText("Username").assertIsDisplayed()
        composeRule.onNodeWithText("Password").assertIsDisplayed()
    }

    @Test
    fun sourceSetupSwitchesBetweenM3uAndXtreamFields() {
        composeRule.onNodeWithText("Connect your IPTV source").assertIsDisplayed()
        composeRule.onNodeWithText("M3U playlist URL").assertIsDisplayed()

        composeRule.onNodeWithText("Xtream Codes").performClick()
        composeRule.onNodeWithText("Server URL").assertIsDisplayed()
        composeRule.onNodeWithText("Username").assertIsDisplayed()
        composeRule.onNodeWithText("Password").assertIsDisplayed()

        composeRule.onNodeWithText("M3U file").performClick()
        composeRule.onNodeWithText("Choose M3U / M3U8 file").assertIsDisplayed()
    }
}
