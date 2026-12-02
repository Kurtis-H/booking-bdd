// API scenarios by default; `npm run web` adds the browser ones (tagged @web).
export default {
  paths: ["features/api/**/*.feature"],
  import: ["features/support/**/*.ts", "features/steps/**/*.ts"],
  format: ["progress-bar", "html:reports/cucumber.html", "json:reports/cucumber.json"],
  strict: true,
};

export const web = {
  paths: ["features/web/**/*.feature"],
  import: ["features/support/**/*.ts", "features/steps/**/*.ts"],
  format: ["progress-bar", "html:reports/cucumber-web.html"],
  strict: true,
};
