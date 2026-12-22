package com.drift.iptvplayer.ui.mobile

import org.junit.Assert.assertEquals
import org.junit.Test

class MobileCatalogueFilterTest {
    private data class Item(
        val id: String,
        val type: String,
        val name: String,
        val group: String?,
    )

    private val items = listOf(
        Item("1", "TV", "Pokémon News", "Kids"),
        Item("2", "TV", "World Sports", "Sports"),
        Item("3", "MOVIE", "Crème Brûlée", "Drama"),
        Item("4", "TV", "Late Night", "Adult XXX"),
    )

    private fun filter(
        type: String = "TV",
        group: String = "All",
        search: String = "",
        favorites: Set<String> = emptySet(),
        favoritesOnly: Boolean = false,
        kids: Boolean = false,
    ) = MobileCatalogueFilter.filter(
        items = items,
        selectedType = type,
        selectedGroup = group,
        search = search,
        favoriteIds = favorites,
        favoritesOnly = favoritesOnly,
        kidsMode = kids,
        id = Item::id,
        type = Item::type,
        name = Item::name,
        group = Item::group,
    )

    @Test
    fun filtersByContentTypeAndCategory() {
        assertEquals(listOf("3"), filter(type = "MOVIE").map(Item::id))
        assertEquals(listOf("2"), filter(group = "Sports").map(Item::id))
    }

    @Test
    fun searchIgnoresCaseAndAccentsInNamesAndCategories() {
        assertEquals(listOf("1"), filter(search = "pokemon").map(Item::id))
        assertEquals(listOf("3"), filter(type = "MOVIE", search = "creme").map(Item::id))
        assertEquals(listOf("2"), filter(search = "SPORTS").map(Item::id))
    }

    @Test
    fun filtersFavoritesAndKidsContentTogether() {
        assertEquals(listOf("1", "2"), filter(kids = true).map(Item::id))
        assertEquals(listOf("2"), filter(favorites = setOf("2", "4"), favoritesOnly = true, kids = true).map(Item::id))
    }

    @Test
    fun kidsModeHidesAdultLabelsButKeepsUnlabelledAndOrdinaryGroups() {
        val mixed = listOf(
            Item("adult", "TV", "Restricted", "Adult Entertainment"),
            Item("xxx", "TV", "Restricted", "XXX"),
            Item("safe", "TV", "Family", "Family"),
            Item("unknown", "TV", "Uncategorised", null),
            Item("adult-title", "TV", "Adult Premium", "Entertainment"),
        )
        val visible = MobileCatalogueFilter.filter(
            items = mixed,
            selectedType = "TV",
            selectedGroup = "All",
            search = "",
            favoriteIds = emptySet(),
            favoritesOnly = false,
            kidsMode = true,
            id = Item::id,
            type = Item::type,
            name = Item::name,
            group = Item::group,
        )
        assertEquals(listOf("safe", "unknown"), visible.map(Item::id))
    }

    @Test
    fun radiosOnlyKeepsChannelsWithRadioInNameOrGroup() {
        val mixed = listOf(
            Item("tv", "TV", "Alpha Radio", "Greece"),
            Item("news", "TV", "News 24", "News"),
            Item("gr", "TV", "ERA", "Ραδιόφωνο"),
        )
        assertEquals(
            listOf("tv", "gr"),
            MobileCatalogueFilter.filter(
                items = mixed,
                selectedType = "TV",
                selectedGroup = "All",
                search = "",
                favoriteIds = emptySet(),
                favoritesOnly = false,
                kidsMode = false,
                id = Item::id,
                type = Item::type,
                name = Item::name,
                group = Item::group,
                radiosOnly = true,
            ).map(Item::id),
        )
    }

    @Test
    fun allCategoryIncludesItemsWithoutAGroup() {
        val ungrouped = listOf(Item("5", "TV", "Local", null))
        assertEquals(listOf("5"), MobileCatalogueFilter.filter(
            items = ungrouped,
            selectedType = "TV",
            selectedGroup = "All",
            search = "",
            favoriteIds = emptySet(),
            favoritesOnly = false,
            kidsMode = false,
            id = Item::id,
            type = Item::type,
            name = Item::name,
            group = Item::group,
        ).map(Item::id))
    }
}
