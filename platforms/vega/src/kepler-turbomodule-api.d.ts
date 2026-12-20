declare module "@amazon-devices/keplerscript-turbomodule-api" {
  export type KeplerTurboModule = object;
  export const TurboModuleRegistry: {
    get<T>(name: string): T | null;
    getEnforcing<T>(name: string): T;
  };
}
