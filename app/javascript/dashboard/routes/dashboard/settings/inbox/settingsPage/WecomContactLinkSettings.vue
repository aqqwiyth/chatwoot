<script setup>
import { ref } from 'vue';
import { useI18n } from 'vue-i18n';
import InboxesAPI from 'dashboard/api/inboxes';
import SettingsFieldSection from 'dashboard/components-next/Settings/SettingsFieldSection.vue';
import Button from 'dashboard/components-next/button/Button.vue';
import Input from 'dashboard/components-next/input/Input.vue';
import { useAlert } from 'dashboard/composables';
import { copyTextToClipboard } from 'shared/helpers/clipboard';

const props = defineProps({ inboxId: { type: Number, required: true } });
const { t } = useI18n();
const scene = ref('');
const sceneParam = ref('');
const url = ref('');
const error = ref('');
const generating = ref(false);

const resetResult = () => {
  url.value = '';
  error.value = '';
};

const generateLink = async () => {
  resetResult();
  generating.value = true;
  try {
    const { data } = await InboxesAPI.createWecomContactLink(
      props.inboxId,
      scene.value,
      sceneParam.value
    );
    url.value = data.url;
  } catch (requestError) {
    error.value =
      requestError.response?.data?.message ||
      t('INBOX_MGMT.SETTINGS_POPUP.WECOM_CUSTOMER_SERVICE.CONTACT_LINK.ERROR');
  } finally {
    generating.value = false;
  }
};

const copyLink = async () => {
  try {
    await copyTextToClipboard(url.value);
    useAlert(
      t('INBOX_MGMT.SETTINGS_POPUP.WECOM_CUSTOMER_SERVICE.CONTACT_LINK.COPIED')
    );
  } catch {
    useAlert(
      t(
        'INBOX_MGMT.SETTINGS_POPUP.WECOM_CUSTOMER_SERVICE.CONTACT_LINK.COPY_ERROR'
      )
    );
  }
};
</script>

<template>
  <SettingsFieldSection
    :label="
      t('INBOX_MGMT.SETTINGS_POPUP.WECOM_CUSTOMER_SERVICE.CONTACT_LINK.TITLE')
    "
    :help-text="
      t(
        'INBOX_MGMT.SETTINGS_POPUP.WECOM_CUSTOMER_SERVICE.CONTACT_LINK.DESCRIPTION'
      )
    "
  >
    <form class="flex flex-col gap-4" @submit.prevent="generateLink">
      <div class="grid gap-4 sm:grid-cols-2">
        <Input
          v-model="scene"
          :label="
            t(
              'INBOX_MGMT.SETTINGS_POPUP.WECOM_CUSTOMER_SERVICE.CONTACT_LINK.SCENE'
            )
          "
          :disabled="generating"
          maxlength="32"
          @input="resetResult"
        />
        <Input
          v-model="sceneParam"
          :label="
            t(
              'INBOX_MGMT.SETTINGS_POPUP.WECOM_CUSTOMER_SERVICE.CONTACT_LINK.SCENE_PARAM'
            )
          "
          :disabled="generating"
          @input="resetResult"
        />
      </div>
      <div>
        <Button type="submit" :disabled="generating" :is-loading="generating">
          {{
            t(
              'INBOX_MGMT.SETTINGS_POPUP.WECOM_CUSTOMER_SERVICE.CONTACT_LINK.GENERATE'
            )
          }}
        </Button>
      </div>
      <p v-if="error" role="alert" class="text-sm text-n-ruby-9">
        {{ error }}
      </p>
      <div v-if="url" class="flex flex-wrap items-end gap-2">
        <Input
          :model-value="url"
          :label="
            t(
              'INBOX_MGMT.SETTINGS_POPUP.WECOM_CUSTOMER_SERVICE.CONTACT_LINK.RESULT'
            )
          "
          class="grow"
          readonly
        />
        <Button type="button" variant="outline" @click="copyLink">
          {{
            t(
              'INBOX_MGMT.SETTINGS_POPUP.WECOM_CUSTOMER_SERVICE.CONTACT_LINK.COPY'
            )
          }}
        </Button>
      </div>
    </form>
  </SettingsFieldSection>
</template>
