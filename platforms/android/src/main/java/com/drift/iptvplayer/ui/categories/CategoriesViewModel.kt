package com.drift.iptvplayer.ui.categories

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.flatMapLatest
import kotlinx.coroutines.flow.flowOn
import kotlinx.coroutines.flow.map
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import com.drift.iptvplayer.IptvApp
import com.drift.iptvplayer.data.AdultContent
import com.drift.iptvplayer.data.Channel
import com.drift.iptvplayer.data.ContentType
import com.drift.iptvplayer.data.db.toDomain
import com.drift.iptvplayer.ui.channels.ChannelsUiState
import com.drift.iptvplayer.ui.channels.normalizeForSearch
import kotlinx.coroutines.flow.flowOf

data class CategoryBrowseState(
    val categories: List<String> = emptyList(),
    val selected: String? = null,
    val items: List<Channel> = emptyList(),
    val categoryCounts: Map<String, Int> = emptyMap(),
    val loading: Boolean = true,
    val searchQuery: String = "",
    val favoriteIds: Set<String> = emptySet(),
)

@OptIn(ExperimentalCoroutinesApi::class)
class CategoriesViewModel : ViewModel() {

    private val app = IptvApp.get()
    private val dao = app.database.channelDao()
    private val type = MutableStateFlow<ContentType?>(null)
    private val selected = MutableStateFlow<String?>(null)
    private val radiosOnly = MutableStateFlow(false)
    private val searchQuery = MutableStateFlow("")

    private val kids = app.kidsMode
    private val profileId = app.activeProfileId

    private val favoriteIds = profileId.flatMapLatest { dao.observeFavoriteIds(it) }
        .map { LinkedHashSet(it) }
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), emptySet())

    private val categories = combine(type, kids, radiosOnly) { t, k, radios -> Triple(t, k, radios) }.flatMapLatest { (t, k, radios) ->
        if (t == null) flowOf(emptyList())
        else if (radios) {
            dao.observeChannels().map { channels ->
                channels.asSequence()
                    .filter { it.type == ContentType.TV.name && isRadio(it.name, it.groupTitle) }
                    .filterNot { k && AdultContent.isAdultContent(it.name, it.groupTitle) }
                    .map { it.groupTitle?.takeIf(String::isNotBlank) ?: ChannelsUiState.UNCATEGORIZED }
                    .distinct()
                    .toList()
            }
        } else dao.observeGroupTitlesByType(t.name).map { titles ->
            titles.map { it ?: ChannelsUiState.UNCATEGORIZED }.distinct()
                .filterNot { k && AdultContent.isAdultCategory(it) }
        }
    }

    private val typedChannels = combine(type, kids, radiosOnly) { t, k, radios -> Triple(t, k, radios) }.flatMapLatest { (t, k, radios) ->
        if (t == null) flowOf(emptyList())
        else dao.observeChannels().map { channels ->
            channels.asSequence()
                .filter { it.type == t.name }
                .filterNot { k && AdultContent.isAdultContent(it.name, it.groupTitle) }
                .filter { !radios || isRadio(it.name, it.groupTitle) }
                .map { it.toDomain() }
                .toList()
        }
    }

    private val libraryItems = combine(
        combine(type, selected, radiosOnly, searchQuery) { t, c, radios, query ->
            LibraryQuery(t, c, radios, query)
        },
        typedChannels,
        favoriteIds,
        kids,
        profileId,
    ) { query, all, favs, _, profile ->
        LibraryInputs(query, all, favs, profile)
    }.flatMapLatest { inputs ->
        val t = inputs.query.type
        val selectedCategory = inputs.query.selected
        val radios = inputs.query.radiosOnly
        val needle = normalizeForSearch(inputs.query.search)
        when {
            t == null -> flowOf(null)
            needle.isNotBlank() -> flowOf(
                inputs.all.filter { channel ->
                    normalizeForSearch(channel.name).contains(needle) ||
                        normalizeForSearch(channel.groupTitle.orEmpty()).contains(needle)
                },
            )
            selectedCategory == ChannelsUiState.FAVORITES || selectedCategory == ChannelsUiState.MY_LIST ->
                flowOf(inputs.favs.mapNotNull { id -> inputs.all.firstOrNull { it.id == id } })
            selectedCategory == ChannelsUiState.CONTINUE_WATCHING && t == ContentType.MOVIE ->
                dao.observeContinueWatching(inputs.profile, ContentType.MOVIE.name, 60_000L, 40)
                    .map { rows -> rows.map { it.channel.toDomain() }.filterKids(kids.value) }
            selectedCategory == ChannelsUiState.CONTINUE_WATCHING && t == ContentType.SERIES ->
                dao.observeContinueWatchingEpisodes(inputs.profile, 60_000L, 40)
                    .map { rows ->
                        rows.mapNotNull { row ->
                            inputs.all.firstOrNull { it.id == row.episode.seriesChannelId }
                        }.distinctBy { it.id }.filterKids(kids.value)
                    }
            selectedCategory == ChannelsUiState.RECENTLY_WATCHED && t == ContentType.SERIES ->
                dao.observeRecentlyWatchedSeries(inputs.profile, 40)
                    .map { rows -> rows.map { it.toDomain() }.filterKids(kids.value) }
            selectedCategory == ChannelsUiState.RECENTLY_WATCHED ->
                dao.observeRecentlyWatchedChannels(inputs.profile, t.name, 40)
                    .map { rows -> rows.map { it.channel.toDomain() }.filterKids(kids.value) }
            selectedCategory == null -> flowOf(emptyList())
            selectedCategory == ChannelsUiState.UNCATEGORIZED ->
                combine(
                    dao.observeByTypeUncategorized(t.name),
                    dao.observeByTypeAndGroup(t.name, selectedCategory),
                ) { a, b -> (a + b).map { it.toDomain() } }
            else -> dao.observeByTypeAndGroup(t.name, selectedCategory).map { list -> list.map { it.toDomain() } }
        }.map { list ->
            val visible = list?.filterKids(kids.value)
            if (visible == null || !radios) visible
            else visible.filter { isRadio(it.name, it.groupTitle) }
        }
    }.flowOn(Dispatchers.Default)

    val state: StateFlow<CategoryBrowseState> =
        combine(categories, selected, libraryItems, typedChannels, combine(searchQuery, favoriteIds) { q, f -> q to f }) { cats, sel, list, all, searchFav ->
            val extras = buildList {
                add(if (type.value == ContentType.TV) ChannelsUiState.FAVORITES else ChannelsUiState.MY_LIST)
                if (type.value != ContentType.TV) add(ChannelsUiState.CONTINUE_WATCHING)
                add(ChannelsUiState.RECENTLY_WATCHED)
            }
            val allCats = extras + cats.filterNot { it in extras }
            val searching = searchFav.first.isNotBlank()
            val effective = when {
                searching -> sel
                sel != null && sel in allCats -> sel
                else -> cats.firstOrNull() ?: allCats.firstOrNull()
            }
            if (!searching && effective != sel && effective != null) selected.value = effective
            val counts = all.groupingBy {
                it.groupTitle?.takeIf(String::isNotBlank) ?: ChannelsUiState.UNCATEGORIZED
            }.eachCount().toMutableMap()
            counts[ChannelsUiState.FAVORITES] = all.count { it.id in searchFav.second }
            counts[ChannelsUiState.MY_LIST] = counts[ChannelsUiState.FAVORITES] ?: 0
            CategoryBrowseState(
                categories = allCats,
                selected = effective,
                items = list.orEmpty(),
                categoryCounts = counts,
                loading = list == null && type.value != null,
                searchQuery = searchFav.first,
                favoriteIds = searchFav.second,
            )
        }.stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), CategoryBrowseState())

    fun load(contentType: ContentType, initialCategory: String?, radios: Boolean = false) {
        radiosOnly.value = radios
        searchQuery.value = ""
        if (type.value != contentType || radios) {
            type.value = contentType
            selected.value = initialCategory
        } else if (initialCategory != null) {
            selected.value = initialCategory
        }
    }

    fun select(category: String) {
        searchQuery.value = ""
        selected.value = category
    }

    fun setSearchQuery(query: String) {
        searchQuery.value = query
    }

    fun refresh() {
        app.appScope.launch { app.refreshUseCase(force = true) }
    }

    fun toggleFavorite(channelId: String) {
        viewModelScope.launch {
            val profile = profileId.value
            if (channelId in favoriteIds.value) dao.removeFavorite(profile, channelId)
            else dao.addFavorite(profile, channelId)
        }
    }

    private fun isRadio(name: String, groupTitle: String?): Boolean {
        val haystack = "$name ${groupTitle.orEmpty()}".lowercase()
        return haystack.contains("radio") || haystack.contains("ραδι") || haystack.contains("radyo")
    }

    private data class LibraryQuery(
        val type: ContentType?,
        val selected: String?,
        val radiosOnly: Boolean,
        val search: String,
    )

    private data class LibraryInputs(
        val query: LibraryQuery,
        val all: List<Channel>,
        val favs: Set<String>,
        val profile: String,
    )
}

internal fun List<Channel>.filterKids(kids: Boolean): List<Channel> =
    if (!kids) this else filterNot { AdultContent.isAdultContent(it.name, it.groupTitle) }
