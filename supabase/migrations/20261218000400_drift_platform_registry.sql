-- Expand registration identifiers to the complete DRIFT target platform matrix.
alter table public.drift_devices
  drop constraint if exists drift_devices_platform_check;

alter table public.drift_devices
  add constraint drift_devices_platform_check
  check (platform in (
    'android',
    'android_tv',
    'fire_tv_android',
    'fire_tv_vega',
    'ios',
    'ipados',
    'macos',
    'tvos',
    'tizen',
    'webos',
    'roku',
    'vidaa',
    'whale',
    'titan',
    'web_tv',
    'windows'
  ));
