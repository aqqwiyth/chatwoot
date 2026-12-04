<script setup>
import { computed, useTemplateRef } from 'vue';
import ContactPanel from 'dashboard/routes/dashboard/conversation/ContactPanel.vue';
import PluginPanel from 'dashboard/components-next/Conversation/PluginPanel/PluginPanel.vue';
import PanelResizeHandle from 'dashboard/components-next/PanelResizeHandle.vue';
import { useMapGetter } from 'dashboard/composables/store';
import { useUISettings } from 'dashboard/composables/useUISettings';
import { usePanelResize } from 'dashboard/composables/usePanelResize';
import { useWindowSize } from '@vueuse/core';
import { vOnClickOutside } from '@vueuse/components';
import wootConstants from 'dashboard/constants/globals';
import { SIDEPANELS } from 'dashboard/constants/sidepanels';
import { PLUGIN_PANEL_WIDTH } from 'dashboard/constants/panelWidths';

defineProps({
  currentChat: {
    required: true,
    type: Object,
  },
});

const { uiSettings, setActiveSidepanel } = useUISettings();
const { width: windowWidth } = useWindowSize();

const sidebarApps = useMapGetter('dashboardApps/getSidebarApps');

const isContactPanelOpen = computed(() => uiSettings.value[SIDEPANELS.CONTACT]);
const isPluginPanelOpen = computed(
  () => uiSettings.value[SIDEPANELS.PLUGIN] && sidebarApps.value.length > 0
);
const showPluginPanel = computed(
  () => isPluginPanelOpen.value && !isContactPanelOpen.value
);

const isSmallScreen = computed(
  () => windowWidth.value < wootConstants.SMALL_SCREEN_BREAKPOINT
);

const closePanel = () => {
  if (isSmallScreen.value) {
    setActiveSidepanel();
  }
};

const panelRef = useTemplateRef('panelRef');
const { panelWidth, isResizing, onResizeStart, resetWidth } = usePanelResize({
  panelRef,
  settingKey: 'plugin_panel_width',
  handleEdge: 'start',
  minWidth: PLUGIN_PANEL_WIDTH.MIN,
  maxWindowRatio: PLUGIN_PANEL_WIDTH.MAX_WINDOW_RATIO,
});
const customWidth = computed(() => showPluginPanel.value && panelWidth.value);
</script>

<template>
  <div
    v-if="isContactPanelOpen || isPluginPanelOpen"
    ref="panelRef"
    v-on-click-outside="[
      () => closePanel(),
      {
        ignore: [
          'dialog.ProseMirror-prompt-backdrop',
          '[data-popover-content]',
          '[data-popover-backdrop]',
        ],
      },
    ]"
    class="bg-n-surface-2 h-full overflow-hidden flex flex-col fixed top-0 z-40 w-full max-w-sm transition-transform duration-300 ease-in-out ltr:right-0 rtl:left-0 md:w-[320px] md:min-w-[320px] ltr:border-l rtl:border-r border-n-weak 2xl:min-w-[360px] 2xl:w-[360px] shadow-lg md:shadow-none"
    :class="[
      showPluginPanel ? 'md:relative' : 'md:static',
      customWidth &&
        'md:max-w-none md:!w-[var(--panel-width)] md:!min-w-[var(--panel-width)]',
    ]"
    :style="customWidth ? { '--panel-width': `${customWidth}px` } : undefined"
  >
    <div class="flex flex-1 overflow-auto">
      <ContactPanel
        v-if="isContactPanelOpen"
        :conversation-id="currentChat.id"
        :inbox-id="currentChat.inbox_id"
      />
      <PluginPanel v-else :current-chat="currentChat" />
    </div>
    <PanelResizeHandle
      v-if="showPluginPanel"
      edge="start"
      :is-resizing="isResizing"
      @resize-start="onResizeStart"
      @reset="resetWidth"
    />
  </div>
  <template v-else />
</template>
