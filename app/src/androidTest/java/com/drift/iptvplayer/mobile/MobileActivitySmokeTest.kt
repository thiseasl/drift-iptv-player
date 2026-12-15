package com.drift.iptvplayer.mobile

import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.junit4.createAndroidComposeRule
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.onAllNodesWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performTextInput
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
    @Test
    fun profileMenuExposesCreateAndRenameActions() {
        composeRule.waitUntil(timeoutMillis = 5_000) {
            composeRule.onAllNodesWithText("Main Profile").fetchSemanticsNodes().isNotEmpty()
        }
        composeRule.onNodeWithText("Main Profile").performClick()
        composeRule.onNodeWithText("Add profile").assertIsDisplayed()
        composeRule.onNodeWithText("Rename active profile").assertIsDisplayed()
    }

    @Test
    fun creatingProfileMakesItTheActiveProfile() {
        composeRule.waitUntil(timeoutMillis = 5_000) {
            composeRule.onAllNodesWithText("Main Profile").fetchSemanticsNodes().isNotEmpty()
        }
        composeRule.onNodeWithText("Main Profile").performClick()
        composeRule.onNodeWithText("Add profile").performClick()
        composeRule.onNodeWithText("Profile name").performTextInput("Kids profile")
        composeRule.onNodeWithText("Save").performClick()
        composeRule.waitUntil(timeoutMillis = 5_000) {
            composeRule.onAllNodesWithText("Kids profile").fetchSemanticsNodes().isNotEmpty()
        }
        composeRule.onNodeWithText("Kids profile").assertIsDisplayed()
    }
    @Test
    fun createProfileDialogExposesKidsProfileSetting() {
        composeRule.waitUntil(timeoutMillis = 5_000) {
            composeRule.onAllNodesWithText("Main Profile").fetchSemanticsNodes().isNotEmpty()
        }
        composeRule.onNodeWithText("Main Profile").performClick()
        composeRule.onNodeWithText("Add profile").performClick()

        composeRule.onNodeWithText("Create profile").assertIsDisplayed()
        composeRule.onNodeWithText("Kids profile").assertIsDisplayed()
        composeRule.onNodeWithText("Hide adult categories in this profile.").assertIsDisplayed()
        composeRule.onNodeWithText("Cancel").performClick()
    }

    @Test
    fun xtreamSetupValidatesServerAndUsernameBeforeNetworkRequests() {
        composeRule.onNodeWithText("Xtream Codes").performClick()
        composeRule.onNodeWithText("Save and connect").performClick()
        composeRule.onNodeWithText("Enter your Xtream server URL.").assertIsDisplayed()

        composeRule.onNodeWithText("Server URL").performTextInput("https://provider.example")
        composeRule.onNodeWithText("Save and connect").performClick()
        composeRule.onNodeWithText("Enter your Xtream username.").assertIsDisplayed()
    }

}