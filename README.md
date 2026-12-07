# SHARARAH RP — SH Drone Delivery

A Qbox drone-delivery storefront designed to be opened through the supported in-game phone integration. The `/drone` command is **not** a shop-opening command in this build; it only displays a reminder to open the Drone Delivery app on the phone.

## Dependencies

- `qbx_core`
- `ox_lib`
- `ox_inventory`
- `ox_target`
- A supported phone resource (the adapter currently checks SH-Phone, LB Phone, Quasar, YSeries, and Nash Phone)

## Installation

1. Extract the `sh_drone_delivery` folder into your server's resources directory.
2. Ensure the dependencies and your phone resource start before this resource.
3. Add this to `server.cfg` after those dependencies and the phone resource:

```cfg
ensure ox_lib
ensure qbx_core
ensure ox_inventory
ensure ox_target
ensure SH-Phone  # use your phone resource's exact folder/resource name
ensure sh_drone_delivery
```

4. Check `config.lua` and adjust the payment method, delivery fee, delay, and product catalogue.
5. Restart the server and open **Drone Delivery** from the in-game phone.

> The phone adapter detects resource names exactly as listed in `client/phone.lua`. If your phone resource uses a different resource folder name or a different custom-app API, the app may not register automatically. Confirm compatibility with your installed phone version before release.

## Important: command behavior

- `/drone` does **not** open the storefront UI in this version. It only displays a notification directing the player to the phone app.
- The `OpenDroneShop` client export in this build also displays that notification; it does not open the storefront.
- The phone adapter registers the NUI URL with the detected phone integration. The phone's custom-app support must be compatible with the adapter for the app to open correctly.

## Configuration

Edit `config.lua`:

- `Config.Payment`: `bank` or `cash`
- `Config.DeliveryDelaySeconds`: delay before dispatch
- `Config.DeliveryFee`: delivery fee
- `Config.Products`: catalogue; each item name must exist in `ox_inventory`
- Drone/package model and movement settings

## Included files

- `client/`: storefront callbacks, phone adapter, drone and package behavior
- `server/`: order/payment/inventory logic
- `web/`: storefront UI and app icon
- `config.lua`: resource configuration

## Before public release

Test the exact phone resource/version used by your server, including app registration and opening the embedded UI. Also test checkout, insufficient funds, inventory capacity, package collection, and deliveries with multiple players. Phone APIs and resource names can differ between versions.

## Support

This resource is provided by SHARARAH Scripts. Keep the resource folder name `sh_drone_delivery` unless you also update references to that name.
