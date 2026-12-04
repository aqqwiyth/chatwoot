<script setup>
import Button from 'dashboard/components-next/button/Button.vue';
import ButtonGroup from 'dashboard/components-next/buttonGroup/ButtonGroup.vue';
import { useUISettings } from 'dashboard/composables/useUISettings';
import { computed } from 'vue';
import { useI18n } from 'vue-i18n';
import { SIDEPANELS } from 'dashboard/constants/sidepanels';
import { useMapGetter } from 'dashboard/composables/store';
import { useKeyboardEvents } from 'dashboard/composables/useKeyboardEvents';

const { t } = useI18n();
const { uiSettings, setActiveSidepanel } = useUISettings();

const sidebarApps = useMapGetter('dashboardApps/getSidebarApps');

const pluginButtonTooltip = computed(() =>
  sidebarApps.value.length === 1
    ? sidebarApps.value[0].title
    : t('CONVERSATION.SIDEBAR.PLUGINS')
);

const isContactSidebarOpen = computed(
  () => uiSettings.value[SIDEPANELS.CONTACT]
);
const isPluginPanelOpen = computed(() => uiSettings.value[SIDEPANELS.PLUGIN]);

const toggleConversationSidebarToggle = () => {
  setActiveSidepanel(isContactSidebarOpen.value ? null : SIDEPANELS.CONTACT);
};

const keyboardEvents = {
  'Alt+KeyO': {
    action: toggleConversationSidebarToggle,
  },
};
useKeyboardEvents(keyboardEvents);
</script>

<template>
  <ButtonGroup
    class="flex flex-col justify-center items-center absolute top-36 xl:top-24 ltr:right-2 rtl:left-2 bg-n-solid-2/90 backdrop-blur-lg border border-n-weak/50 rounded-full gap-1.5 p-1.5 shadow-sm transition-shadow duration-200 hover:shadow !z-20"
  >
    <Button
      v-tooltip.top="$t('CONVERSATION.SIDEBAR.CONTACT')"
      ghost
      slate
      sm
      class="!rounded-full transition-all duration-[250ms] ease-out active:!scale-95 active:!brightness-105 active:duration-75"
      :class="{
        'bg-n-alpha-2 active:shadow-sm': isContactSidebarOpen,
      }"
      icon="i-ph-user-bold"
      @click="setActiveSidepanel(SIDEPANELS.CONTACT)"
    />
    <Button
      v-if="sidebarApps.length"
      v-tooltip.bottom="pluginButtonTooltip"
      ghost
      slate
      sm
      class="!rounded-full transition-all duration-[250ms] ease-out active:!scale-95 active:!brightness-105 active:duration-75"
      :class="{
        'bg-n-alpha-2 active:shadow-sm': isPluginPanelOpen,
      }"
      icon="i-lucide-blocks"
      @click="setActiveSidepanel(SIDEPANELS.PLUGIN)"
    />
  </ButtonGroup>
</template>
