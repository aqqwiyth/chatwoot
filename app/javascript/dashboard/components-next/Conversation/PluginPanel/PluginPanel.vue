<script setup>
import { computed, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import Draggable from 'vuedraggable';
import { useMapGetter } from 'dashboard/composables/store';
import { useUISettings } from 'dashboard/composables/useUISettings';
import SidebarActionsHeader from 'dashboard/components-next/SidebarActionsHeader.vue';
import PluginFrame from './PluginFrame.vue';

defineProps({
  currentChat: { type: Object, required: true },
});

const { t } = useI18n();
const { uiSettings, updateUISettings, setActiveSidepanel } = useUISettings();
const sidebarApps = useMapGetter('dashboardApps/getSidebarApps');

const refreshCount = ref(0);

// Apps missing from the saved order (newly added) keep their default order at the end
const plugins = computed(() => {
  const order = uiSettings.value.plugin_order || [];
  const rank = ({ id }) => {
    const index = order.indexOf(id);
    return index === -1 ? order.length : index;
  };
  return [...sidebarApps.value].sort((a, b) => rank(a) - rank(b));
});

const activePlugin = computed(
  () =>
    plugins.value.find(({ id }) => id === uiSettings.value.active_plugin_id) ||
    plugins.value[0]
);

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

const selectPlugin = id => {
  updateUISettings({ active_plugin_id: id });
};

const savePluginOrder = orderedPlugins => {
  updateUISettings({ plugin_order: orderedPlugins.map(({ id }) => id) });
};
</script>

<template>
  <div class="flex flex-col size-full min-h-0">
    <SidebarActionsHeader
      :title="activePlugin.title"
      :buttons="headerButtons"
      @click="refresh"
      @close="setActiveSidepanel()"
    />
    <Draggable
      v-if="plugins.length > 1"
      :model-value="plugins"
      item-key="id"
      animation="200"
      ghost-class="opacity-50"
      class="flex flex-shrink-0 gap-4 px-4 overflow-x-auto border-b border-n-weak"
      @update:model-value="savePluginOrder"
    >
      <template #item="{ element }">
        <button
          type="button"
          class="relative flex-shrink-0 py-2.5 select-none cursor-grab active:cursor-grabbing text-button after:absolute after:bottom-px after:inset-x-0 after:h-0.5 after:rounded-full hover:text-n-slate-12"
          :class="
            element.id === activePlugin.id
              ? 'text-n-blue-11 after:bg-n-brand'
              : 'text-n-slate-11 after:bg-transparent'
          "
          @click="selectPlugin(element.id)"
        >
          {{ element.title }}
        </button>
      </template>
    </Draggable>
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
