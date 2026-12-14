package com.drift.iptvplayer.data.settings

import org.junit.Assert.assertEquals
import org.junit.Assert.assertThrows
import org.junit.Test

class PlaylistNamePolicyTest {
    @Test
    fun trimsWhitespace() {
        assertEquals("Movies", PlaylistNamePolicy.normalize("  Movies  "))
    }

    @Test
    fun rejectsBlankNames() {
        assertThrows(IllegalArgumentException::class.java) {
            PlaylistNamePolicy.normalize("  ")
        }
    }

    @Test
    fun rejectsNamesLongerThanEightyCharacters() {
        assertThrows(IllegalArgumentException::class.java) {
            PlaylistNamePolicy.normalize("x".repeat(81))
        }
    }

    @Test
    fun rejectsCaseInsensitiveDuplicates() {
        assertThrows(IllegalArgumentException::class.java) {
            PlaylistNamePolicy.normalize("sports", listOf("Sports", "Movies"))
        }
    }

    @Test
    fun permitsSameNameWhenRenamingTheExistingPlaylist() {
        assertEquals("Sports", PlaylistNamePolicy.normalize("Sports", listOf("Movies")))
    }
}
