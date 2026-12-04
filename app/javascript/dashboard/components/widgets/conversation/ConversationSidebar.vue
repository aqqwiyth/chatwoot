<script setup>
import { computed, ref } from 'vue';
import ContactPanel from 'dashboard/routes/dashboard/conversation/ContactPanel.vue';
import PluginPanel from 'dashboard/components-next/Conversation/PluginPanel/PluginPanel.vue';
import { useMapGetter } from 'dashboard/composables/store';
import { useUISettings } from 'dashboard/composables/useUISettings';
import { useEventListener, useWindowSize } from '@vueuse/core';
import { vOnClickOutside } from '@vueuse/components';
import wootConstants from 'dashboard/constants/globals';
import { SIDEPANELS } from 'dashboard/constants/sidepanels';
import { PLUGIN_PANEL_WIDTH } from 'dashboard/constants/dashboardApps';

defineProps({
  currentChat: {
    required: true,
    type: Object,
  },
});

const { uiSettings, updateUISettings, setActiveSidepanel } = useUISettings();
const { width: windowWidth } = useWindowSize();

const sidebarApps = useMapGetter('dashboardApps/getSidebarApps');
const isRTL = useMapGetter('accounts/isRTL');

const isContactPanelOpen = computed(() => uiSettings.value[SIDEPANELS.CONTACT]);
const isPluginPanelOpen = computed(
  () => uiSettings.value[SIDEPANELS.PLUGIN] && sidebarApps.value.length > 0
);

const isSmallScreen = computed(
  () => windowWidth.value < wootConstants.SMALL_SCREEN_BREAKPOINT
);

const closePanel = () => {
  if (isSmallScreen.value) {
    setActiveSidepanel();
  }
};

const pluginPanelWidth = ref(
  uiSettings.value.plugin_panel_width || PLUGIN_PANEL_WIDTH.DEFAULT
);
const isResizing = ref(false);
let startX = 0;
let startWidth = 0;

const clampWidth = width => {
  const max = Math.max(
    PLUGIN_PANEL_WIDTH.MIN,
    Math.floor(windowWidth.value * PLUGIN_PANEL_WIDTH.MAX_WINDOW_RATIO)
  );
  return Math.min(Math.max(width, PLUGIN_PANEL_WIDTH.MIN), max);
};

const appliedPluginPanelWidth = computed(() =>
  clampWidth(pluginPanelWidth.value)
);

const getClientX = event =>
  event.touches ? event.touches[0].clientX : event.clientX;

const onResizeStart = event => {
  isResizing.value = true;
  startX = getClientX(event);
  startWidth = appliedPluginPanelWidth.value;
  Object.assign(document.body.style, {
    cursor: 'col-resize',
    userSelect: 'none',
  });
  event.preventDefault();
};

const onResizeMove = event => {
  if (!isResizing.value) return;
  // The panel sits on the end side, so dragging towards the start widens it
  const delta = isRTL.value
    ? getClientX(event) - startX
    : startX - getClientX(event);
  pluginPanelWidth.value = clampWidth(startWidth + delta);
};

const onResizeEnd = () => {
  if (!isResizing.value) return;
  isResizing.value = false;
  Object.assign(document.body.style, { cursor: '', userSelect: '' });
  updateUISettings({ plugin_panel_width: pluginPanelWidth.value });
};

const resetPluginPanelWidth = () => {
  pluginPanelWidth.value = PLUGIN_PANEL_WIDTH.DEFAULT;
  updateUISettings({ plugin_panel_width: PLUGIN_PANEL_WIDTH.DEFAULT });
};

useEventListener(document, 'mousemove', onResizeMove);
useEventListener(document, 'mouseup', onResizeEnd);
useEventListener(document, 'touchmove', onResizeMove, { passive: false });
useEventListener(document, 'touchend', onResizeEnd);
useEventListener(window, 'blur', onResizeEnd);
</script>

<template>
  <div
    v-if="isContactPanelOpen || isPluginPanelOpen"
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
    class="bg-n-surface-2 h-full overflow-hidden flex flex-col fixed top-0 z-40 w-full max-w-sm transition-transform duration-300 ease-in-out ltr:right-0 rtl:left-0 ltr:border-l rtl:border-r border-n-weak shadow-lg md:shadow-none"
    :class="
      isContactPanelOpen
        ? 'md:static md:w-[320px] md:min-w-[320px] 2xl:min-w-[360px] 2xl:w-[360px]'
        : 'md:relative md:max-w-none md:w-[var(--plugin-panel-width)] md:min-w-[var(--plugin-panel-width)]'
    "
    :style="
      isContactPanelOpen
        ? undefined
        : { '--plugin-panel-width': `${appliedPluginPanelWidth}px` }
    "
  >
    <div class="flex flex-1 overflow-auto">
      <ContactPanel
        v-if="isContactPanelOpen"
        :conversation-id="currentChat.id"
        :inbox-id="currentChat.inbox_id"
      />
      <PluginPanel v-else :current-chat="currentChat" />
    </div>
    <template v-if="isPluginPanelOpen && !isContactPanelOpen">
      <!-- Keeps the plugin iframe from swallowing mouse events mid-drag -->
      <div v-if="isResizing" class="absolute inset-0 z-10" />
      <div
        class="hidden md:block absolute top-0 h-full w-1 cursor-col-resize z-20 ltr:left-0 rtl:right-0 group"
        @mousedown="onResizeStart"
        @touchstart="onResizeStart"
        @dblclick="resetPluginPanelWidth"
      >
        <div
          class="absolute top-0 h-full w-px ltr:left-0 rtl:right-0 bg-transparent group-hover:bg-n-brand transition-colors"
          :class="{ 'bg-n-brand': isResizing }"
        />
      </div>
    </template>
  </div>
  <template v-else />
</template>
