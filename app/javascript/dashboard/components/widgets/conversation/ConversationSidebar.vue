<script setup>
import { computed } from 'vue';
import ContactPanel from 'dashboard/routes/dashboard/conversation/ContactPanel.vue';
import PluginPanel from 'dashboard/components-next/Conversation/PluginPanel/PluginPanel.vue';
import { useMapGetter } from 'dashboard/composables/store';
import { useUISettings } from 'dashboard/composables/useUISettings';
import { useWindowSize } from '@vueuse/core';
import { vOnClickOutside } from '@vueuse/components';
import wootConstants from 'dashboard/constants/globals';
import { SIDEPANELS } from 'dashboard/constants/sidepanels';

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

const isSmallScreen = computed(
  () => windowWidth.value < wootConstants.SMALL_SCREEN_BREAKPOINT
);

const closePanel = () => {
  if (isSmallScreen.value) {
    setActiveSidepanel();
  }
};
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
    class="bg-n-surface-2 h-full overflow-hidden flex flex-col fixed top-0 z-40 w-full max-w-sm transition-transform duration-300 ease-in-out ltr:right-0 rtl:left-0 md:static md:w-[320px] md:min-w-[320px] ltr:border-l rtl:border-r border-n-weak 2xl:min-w-[360px] 2xl:w-[360px] shadow-lg md:shadow-none"
  >
    <div class="flex flex-1 overflow-auto">
      <ContactPanel
        v-if="isContactPanelOpen"
        :conversation-id="currentChat.id"
        :inbox-id="currentChat.inbox_id"
      />
      <PluginPanel v-else :current-chat="currentChat" />
    </div>
  </div>
  <template v-else />
</template>
