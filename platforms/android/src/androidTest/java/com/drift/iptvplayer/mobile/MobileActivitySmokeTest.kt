package com.drift.iptvplayer.mobile

import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.assertTextContains
import androidx.compose.ui.test.junit4.createAndroidComposeRule
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.onAllNodesWithTag
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.onAllNodesWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performTextInput
import androidx.compose.ui.test.performTextClearance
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
        composeRule.waitUntil(timeoutMillis = 15_000) {
            composeRule.onAllNodesWithTag("mobile.profile.menu").fetchSemanticsNodes().isNotEmpty()
        }
        composeRule.onNodeWithTag("mobile.profile.menu").performClick()
        composeRule.onNodeWithTag("mobile.profile.add").assertIsDisplayed()
        composeRule.onNodeWithTag("mobile.profile.rename").assertIsDisplayed()
    }

    @Test
    fun creatingProfileMakesItTheActiveProfile() {
        composeRule.waitUntil(timeoutMillis = 15_000) {
            composeRule.onAllNodesWithTag("mobile.profile.menu").fetchSemanticsNodes().isNotEmpty()
        }
        composeRule.onNodeWithTag("mobile.profile.menu").performClick()
        composeRule.onNodeWithTag("mobile.profile.add").performClick()
        composeRule.onNodeWithTag("mobile.profile.name").performTextClearance()
        composeRule.onNodeWithTag("mobile.profile.name").performTextInput("Kids profile")
        composeRule.onNodeWithTag("mobile.profile.save").performClick()
        composeRule.waitUntil(timeoutMillis = 20_000) {
            composeRule.onAllNodesWithText("Kids profile").fetchSemanticsNodes().isNotEmpty()
        }
        composeRule.onNodeWithTag("mobile.profile.menu").assertTextContains("Kids profile")
    }
    @Test
    fun createProfileDialogExposesKidsProfileSetting() {
        composeRule.waitUntil(timeoutMillis = 15_000) {
            composeRule.onAllNodesWithTag("mobile.profile.menu").fetchSemanticsNodes().isNotEmpty()
        }
        composeRule.onNodeWithTag("mobile.profile.menu").performClick()
        composeRule.onNodeWithTag("mobile.profile.add").performClick()

        composeRule.onNodeWithTag("mobile.profile.dialog.title").assertIsDisplayed()
        composeRule.onNodeWithTag("mobile.profile.kids").assertIsDisplayed()
        composeRule.onNodeWithTag("mobile.profile.kids.description").assertIsDisplayed()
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


    @Test
    fun invalidM3uUrlIsRejectedBeforeNetworkRequest() {
        composeRule.onNodeWithText("M3U playlist URL").performTextInput("not-a-url")
        composeRule.onNodeWithText("Save and connect").performClick()

        composeRule.onNodeWithText("Enter a valid HTTP or HTTPS playlist URL.")
            .assertIsDisplayed()
    }

    @Test
    fun xtreamServerWithEmbeddedCredentialsIsRejectedBeforeNetworkRequest() {
        composeRule.onNodeWithText("Xtream Codes").performClick()
        composeRule.onNodeWithText("Server URL")
            .performTextInput("https://user:password@provider.example")
        composeRule.onNodeWithText("Username").performTextInput("account")
        composeRule.onNodeWithText("Password").performTextInput("secret")
        composeRule.onNodeWithText("Save and connect").performClick()

        composeRule.onNodeWithText(
            "Enter the Xtream server address without embedded credentials, query parameters or fragments."
        ).assertIsDisplayed()
    }

}
