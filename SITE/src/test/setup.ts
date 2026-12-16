import { config } from '@vue/test-utils';

config.global.stubs = {
  ...config.global.stubs,
  AppLayout: { template: '<div><slot /></div>' },
};
