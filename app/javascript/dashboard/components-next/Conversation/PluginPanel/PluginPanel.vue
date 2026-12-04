<script setup>
import { computed, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useMapGetter } from 'dashboard/composables/store';
import { useUISettings } from 'dashboard/composables/useUISettings';
import SidebarActionsHeader from 'dashboard/components-next/SidebarActionsHeader.vue';
import PluginFrame from './PluginFrame.vue';

defineProps({
  currentChat: { type: Object, required: true },
});

const { t } = useI18n();
const { uiSettings, updateUISettings, setActiveSidepanel } = useUISettings();
const plugins = useMapGetter('dashboardApps/getSidebarApps');

const refreshCount = ref(0);

const activeIndex = computed(() => {
  const index = plugins.value.findIndex(
    ({ id }) => id === uiSettings.value.active_plugin_id
  );
  return Math.max(index, 0);
});
const activePlugin = computed(() => plugins.value[activeIndex.value]);

const headerButtons = computed(() => [
  {
    key: 'refresh',
    icon: 'i-lucide-refresh-cw',
    tooltip: t('CONVERSATION.PLUGIN_PANEL.REFRESH'),
  },
]);

const refresh = () => {
  refreshCount.value += 1;
};

const selectPlugin = index => {
  updateUISettings({ active_plugin_id: plugins.value[index].id });
};
</script>

<template>
  <div class="flex flex-col size-full min-h-0">
    <SidebarActionsHeader
      :title="$t('CONVERSATION.SIDEBAR.PLUGINS')"
      :buttons="headerButtons"
      @click="refresh"
      @close="setActiveSidepanel()"
    />
    <woot-tabs
      v-if="plugins.length > 1"
      :index="activeIndex"
      class="h-10 flex-shrink-0"
      @change="selectPlugin"
    >
      <woot-tabs-item
        v-for="(plugin, index) in plugins"
        :key="plugin.id"
        :index="index"
        :name="plugin.title"
        :show-badge="false"
        is-compact
      />
    </woot-tabs>
    <!-- The key reloads the plugin when the agent switches conversation -->
    <PluginFrame
      :key="`${currentChat.id}-${activePlugin.id}-${refreshCount}`"
      class="flex-1 min-h-0"
      :url="activePlugin.content[0].url"
      :title="activePlugin.title"
      :current-chat="currentChat"
    />
  </div>
</template>
