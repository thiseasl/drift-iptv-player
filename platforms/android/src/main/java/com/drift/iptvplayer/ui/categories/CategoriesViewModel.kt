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
import com.drift.iptvplayer.IptvApp
import com.drift.iptvplayer.data.Channel
import com.drift.iptvplayer.data.ContentType
import com.drift.iptvplayer.data.db.toDomain
import com.drift.iptvplayer.ui.channels.ChannelsUiState
import kotlinx.coroutines.flow.flowOf

data class CategoryBrowseState(
    val categories: List<String> = emptyList(),
    val selected: String? = null,
    val items: List<Channel> = emptyList(),
    val categoryCounts: Map<String, Int> = emptyMap(),
    val loading: Boolean = true,
)

@OptIn(ExperimentalCoroutinesApi::class)
class CategoriesViewModel : ViewModel() {

    private val dao = IptvApp.get().database.channelDao()
    private val type = MutableStateFlow<ContentType?>(null)
    private val selected = MutableStateFlow<String?>(null)
    private val radiosOnly = MutableStateFlow(false)

    private val kids = IptvApp.get().kidsMode

    private val categories = combine(type, kids, radiosOnly) { t, k, radios -> Triple(t, k, radios) }.flatMapLatest { (t, k, radios) ->
        if (t == null) kotlinx.coroutines.flow.flowOf(emptyList())
        else if (radios) {
            dao.observeChannels().map { channels ->
                channels.asSequence()
                    .filter { it.type == ContentType.TV.name && isRadio(it.name, it.groupTitle) }
                    .filterNot { k && com.drift.iptvplayer.data.AdultContent.isAdultContent(it.name, it.groupTitle) }
                    .map { it.groupTitle?.takeIf(String::isNotBlank) ?: ChannelsUiState.UNCATEGORIZED }
                    .distinct()
                    .toList()
            }
        } else dao.observeGroupTitlesByType(t.name).map { titles ->
            titles.map { it ?: ChannelsUiState.UNCATEGORIZED }.distinct()
                .filterNot { k && com.drift.iptvplayer.data.AdultContent.isAdultCategory(it) }
        }
    }

    private val items = combine(type, selected, radiosOnly) { t, c, radios -> Triple(t, c, radios) }.flatMapLatest { (t, c, radios) ->
        when {
            t == null || c == null -> kotlinx.coroutines.flow.flowOf(null)
            c == ChannelsUiState.UNCATEGORIZED ->
                combine(
                    dao.observeByTypeUncategorized(t.name),
                    dao.observeByTypeAndGroup(t.name, c),
                ) { a, b -> (a + b).map { it.toDomain() } }
            else -> dao.observeByTypeAndGroup(t.name, c).map { list -> list.map { it.toDomain() } }
        }.map { list ->
            if (list == null || !radios) list
            else list.filter { isRadio(it.name, it.groupTitle) }
        }
    }.flowOn(Dispatchers.Default)

    private val typedChannels = combine(type, kids, radiosOnly) { t, k, radios -> Triple(t, k, radios) }.flatMapLatest { (t, k, radios) ->
        if (t == null) flowOf(emptyList())
        else dao.observeChannels().map { channels ->
            channels.asSequence()
                .filter { it.type == t.name }
                .filterNot { k && com.drift.iptvplayer.data.AdultContent.isAdultContent(it.name, it.groupTitle) }
                .filter { !radios || isRadio(it.name, it.groupTitle) }
                .map { it.toDomain() }
                .toList()
        }
    }

    val state: StateFlow<CategoryBrowseState> =
        combine(categories, selected, items, typedChannels) { cats, sel, list, all ->
            val effective = sel?.takeIf { it in cats } ?: cats.firstOrNull()
            if (effective != sel && effective != null) selected.value = effective
            val counts = all.groupingBy {
                it.groupTitle?.takeIf(String::isNotBlank) ?: ChannelsUiState.UNCATEGORIZED
            }.eachCount()
            CategoryBrowseState(
                categories = cats,
                selected = effective,
                items = list.orEmpty(),
                categoryCounts = counts,
                loading = list == null,
            )
        }.stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), CategoryBrowseState())

    fun load(contentType: ContentType, initialCategory: String?, radios: Boolean = false) {
        radiosOnly.value = radios
        if (type.value != contentType || radios) {
            type.value = contentType
            selected.value = initialCategory
        } else if (initialCategory != null) {
            selected.value = initialCategory
        }
    }

    fun select(category: String) {
        selected.value = category
    }

    private fun isRadio(name: String, groupTitle: String?): Boolean {
        val haystack = "$name ${groupTitle.orEmpty()}".lowercase()
        return haystack.contains("radio") || haystack.contains("ραδι") || haystack.contains("radyo")
    }
}
