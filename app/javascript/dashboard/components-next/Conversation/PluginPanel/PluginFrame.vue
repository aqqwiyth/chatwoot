<script setup>
import { computed, onMounted, ref, useTemplateRef } from 'vue';
import { useEventListener } from '@vueuse/core';
import { useMapGetter, useStore } from 'dashboard/composables/store';
import { DASHBOARD_APP_EVENTS } from 'dashboard/constants/dashboardApps';
import { isPanelResizing } from 'dashboard/composables/usePanelResize';
import LoadingState from 'dashboard/components/widgets/LoadingState.vue';

const props = defineProps({
  url: { type: String, required: true },
  title: { type: String, required: true },
  currentChat: { type: Object, required: true },
});

const store = useStore();
const currentUser = useMapGetter('getCurrentUser');
const accountId = useMapGetter('getCurrentAccountId');
const getContact = useMapGetter('contacts/getContact');

const frameRef = useTemplateRef('frameRef');
const isLoading = ref(true);

const contactId = computed(() => props.currentChat.meta?.sender?.id);

// Sites that can't listen to window messages can read these query params.
const frameUrl = computed(() => {
  const url = new URL(props.url);
  const context = {
    cw_account_id: accountId.value,
    cw_inbox_id: props.currentChat.inbox_id,
    cw_conversation_id: props.currentChat.id,
    cw_contact_id: contactId.value,
  };
  Object.entries(context).forEach(([key, value]) => {
    if (value) url.searchParams.set(key, value);
  });
  return url;
});

const sendContext = () => {
  const { id, name, email } = currentUser.value;
  const message = {
    event: DASHBOARD_APP_EVENTS.APP_CONTEXT,
    data: {
      conversation: props.currentChat,
      contact: getContact.value(contactId.value),
      currentAgent: { id, name, email },
    },
  };
  // Restrict delivery to the configured site, so customer data doesn't leak
  // if the frame navigates elsewhere.
  frameRef.value?.contentWindow.postMessage(
    JSON.stringify(message),
    frameUrl.value.origin
  );
};

const onFrameLoad = () => {
  isLoading.value = false;
  sendContext();
};

useEventListener(window, 'message', ({ source, data }) => {
  if (
    source === frameRef.value?.contentWindow &&
    data === DASHBOARD_APP_EVENTS.FETCH_INFO
  ) {
    sendContext();
  }
});

onMounted(async () => {
  if (!contactId.value) return;
  await store.dispatch('contacts/show', { id: contactId.value });
  if (!isLoading.value) sendContext();
});
</script>

<template>
  <div class="relative size-full">
    <LoadingState
      v-if="isLoading"
      class="absolute inset-0"
      :message="$t('CONVERSATION.PLUGIN_PANEL.LOADING')"
    />
    <iframe
      ref="frameRef"
      :src="frameUrl.href"
      :title="title"
      class="relative size-full border-0"
      :class="{ 'pointer-events-none': isPanelResizing }"
      @load="onFrameLoad"
    />
  </div>
</template>
