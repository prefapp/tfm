# Changelog

## [3.2.0](https://github.com/prefapp/tfm/compare/azure-aks-v3.1.0...azure-aks-v3.2.0) (2026-12-22)


### Features

* **azure-aks:** optional user-assigned cluster identity ([#1548](https://github.com/prefapp/tfm/issues/1548)) ([92b2115](https://github.com/prefapp/tfm/commit/92b2115bbd67d8e8a2a626bcc7049cd8cb5b9a81))

## [3.1.0](https://github.com/prefapp/tfm/compare/azure-aks-v3.0.3...azure-aks-v3.1.0) (2026-12-22)


### Features

* **azure-aks:** optional API Server VNet Integration and private API ([#1546](https://github.com/prefapp/tfm/issues/1546)) ([5381a11](https://github.com/prefapp/tfm/commit/5381a1112c0692863a6da9f57dd251ce9df6a842))

## [3.0.3](https://github.com/prefapp/tfm/compare/azure-aks-v3.0.2...azure-aks-v3.0.3) (2026-10-01)


### Bug Fixes

* Rename outbound ip value in loadBalancer Profile and add node_resource_group as configurable variable ([#1443](https://github.com/prefapp/tfm/issues/1443)) ([6e74edc](https://github.com/prefapp/tfm/commit/6e74edcccda51e4ff99f202d5e60386200f5056e))

## [3.0.2](https://github.com/prefapp/tfm/compare/azure-aks-v3.0.1...azure-aks-v3.0.2) (2026-09-29)


### Bug Fixes

* fix kubelet identity outputs ([#1441](https://github.com/prefapp/tfm/issues/1441)) ([f08b07b](https://github.com/prefapp/tfm/commit/f08b07b147c34be8d8583324b8535a175939cfda))

## [3.0.1](https://github.com/prefapp/tfm/compare/azure-aks-v3.0.0...azure-aks-v3.0.1) (2026-09-25)


### Bug Fixes

* fix some doc and vars on az-aks module ([#1437](https://github.com/prefapp/tfm/issues/1437)) ([8f4d121](https://github.com/prefapp/tfm/commit/8f4d121c09ecc9f0868219d8d0b64ece72a823fa))

## [3.0.0](https://github.com/prefapp/tfm/compare/azure-aks-v2.0.4...azure-aks-v3.0.0) (2026-09-24)


### ⚠ BREAKING CHANGES

* **azure-aks:** migrate Azure/terraform-azure-aks to Azure/terraform-azurerm-avm-res-containerservice-managedcluster ([#1353](https://github.com/prefapp/tfm/issues/1353))

### Features

* **azure-aks:** migrate Azure/terraform-azure-aks to Azure/terraform-azurerm-avm-res-containerservice-managedcluster ([#1353](https://github.com/prefapp/tfm/issues/1353)) ([33433bb](https://github.com/prefapp/tfm/commit/33433bb01c9c739cd0e4e38fdeb9a221a4945193))

## [2.0.4](https://github.com/prefapp/tfm/compare/azure-aks-v2.0.3...azure-aks-v2.0.4) (2026-08-20)


### Bug Fixes

* add constraint version for azurerm 5.0 ([#1387](https://github.com/prefapp/tfm/issues/1387)) ([cd611c6](https://github.com/prefapp/tfm/commit/cd611c6ab179f1d01e44a555871b997c7f8bd94d))

## [2.0.3](https://github.com/prefapp/tfm/compare/azure-aks-v2.0.2...azure-aks-v2.0.3) (2026-08-19)


### Bug Fixes

* add constraint version for azurerm 5.0 ([#1368](https://github.com/prefapp/tfm/issues/1368)) ([2b30f9b](https://github.com/prefapp/tfm/commit/2b30f9bed63b94aedf8f3af9736bf72bfd83073f))

## [2.0.2](https://github.com/prefapp/tfm/compare/azure-aks-v2.0.1...azure-aks-v2.0.2) (2026-05-25)


### Bug Fixes

* fix azure-aks documentation module ([#1271](https://github.com/prefapp/tfm/issues/1271)) ([26268a8](https://github.com/prefapp/tfm/commit/26268a830987b93e050f88f840e6be02be16fc0c))

## [2.0.1](https://github.com/prefapp/tfm/compare/azure-aks-v2.0.0...azure-aks-v2.0.1) (2026-05-25)


### Bug Fixes

* add upgrade_override as configurable block ([7935fe1](https://github.com/prefapp/tfm/commit/7935fe14155acc518971d7cb5d7a7cb023f568fb))

## [2.0.0](https://github.com/prefapp/tfm/compare/azure-aks-v1.9.3...azure-aks-v2.0.0) (2026-03-17)


### ⚠ BREAKING CHANGES

* **azure-aks:** upgrade dependency to last major and add support for outbound type in aks values ([#961](https://github.com/prefapp/tfm/issues/961))

### Features

* **azure-aks:** upgrade dependency to last major and add support for outbound type in aks values ([#961](https://github.com/prefapp/tfm/issues/961)) ([50386ec](https://github.com/prefapp/tfm/commit/50386ecbc144a12abd3cd52964fbd763270d4601))
* Update README.md ([438096b](https://github.com/prefapp/tfm/commit/438096b068f25a7b7974ca95b4409abefe03da67))

## [1.9.3](https://github.com/prefapp/tfm/compare/azure-aks-v1.9.2...azure-aks-v1.9.3) (2025-12-03)


### Bug Fixes

* update module and tags ([#760](https://github.com/prefapp/tfm/issues/760)) ([daa987b](https://github.com/prefapp/tfm/commit/daa987b6d0d3d31233a8ca2e76f9580ca54449af))

## [1.9.2](https://github.com/prefapp/tfm/compare/azure-aks-v1.9.1...azure-aks-v1.9.2) (2025-04-25)


### Bug Fixes

* Fix kubelet_identity_object_id output ([#632](https://github.com/prefapp/tfm/issues/632)) ([a99a854](https://github.com/prefapp/tfm/commit/a99a8542d34be66e6387a6d56d34d0672a6b21a9))

## [1.9.1](https://github.com/prefapp/tfm/compare/azure-aks-v1.9.0...azure-aks-v1.9.1) (2025-04-24)


### Bug Fixes

* Update role_assignment.tf ([7592841](https://github.com/prefapp/tfm/commit/75928419415d74de12d2d38a602df7aa703c860e))

## [1.9.0](https://github.com/prefapp/tfm/compare/azure-aks-v1.8.1...azure-aks-v1.9.0) (2025-04-24)


### Features

* Update README.md ([a7dfb55](https://github.com/prefapp/tfm/commit/a7dfb55b83447cf3ef08d168ab756e791f322e7a))

## [1.8.1](https://github.com/prefapp/tfm/compare/azure-aks-v1.8.0...azure-aks-v1.8.1) (2025-04-24)


### Bug Fixes

* Fix kubelet_identity_client_id output ([#511](https://github.com/prefapp/tfm/issues/511)) ([5277b83](https://github.com/prefapp/tfm/commit/5277b8306c1ae656f9a193ebce814e89733e5229))

## [1.8.0](https://github.com/prefapp/tfm/compare/azure-aks-v1.7.1...azure-aks-v1.8.0) (2024-10-17)


### Features

* Only stetic changes ([#308](https://github.com/prefapp/tfm/issues/308)) ([4044b0d](https://github.com/prefapp/tfm/commit/4044b0dd4d9334b9aa97a30dd8f8d0ebd627335a))

## [1.7.1](https://github.com/prefapp/tfm/compare/azure-aks-v1.7.0...azure-aks-v1.7.1) (2024-10-14)


### Bug Fixes

* Fix (remove) host AKS output ([#299](https://github.com/prefapp/tfm/issues/299)) ([3cf162d](https://github.com/prefapp/tfm/commit/3cf162da7f75dffc5a860a75f5ac00d74ec7afc7))

## [1.7.0](https://github.com/prefapp/tfm/compare/azure-aks-v1.6.0...azure-aks-v1.7.0) (2024-10-14)


### Features

* Add more AKS module outputs ([#297](https://github.com/prefapp/tfm/issues/297)) ([5e634d4](https://github.com/prefapp/tfm/commit/5e634d4f368f97e246a23735cd257dd763db41c6))

## [1.6.0](https://github.com/prefapp/tfm/compare/azure-aks-v1.5.2...azure-aks-v1.6.0) (2024-09-23)


### Features

* Add upgrade_settings into AKS module ([#161](https://github.com/prefapp/tfm/issues/161)) ([f9692c7](https://github.com/prefapp/tfm/commit/f9692c7a3f3cec83a7695b6db914451da689ae8f))
* Deploy release ([#127](https://github.com/prefapp/tfm/issues/127)) ([2d5c56b](https://github.com/prefapp/tfm/commit/2d5c56bcd9f1443136a9a4c34e19a3874dcf7ea5))

## [1.5.2](https://github.com/prefapp/tfm/compare/azure-aks-v1.5.1...azure-aks-v1.5.2) (2024-08-01)


### Bug Fixes

* add cluster_issuer output to the aks module ([#113](https://github.com/prefapp/tfm/issues/113)) ([848f3f4](https://github.com/prefapp/tfm/commit/848f3f4155584a28d56a19d2a3acacda7dc700f0))

## [1.5.1](https://github.com/prefapp/tfm/compare/azure-aks-v1.5.0...azure-aks-v1.5.1) (2024-08-01)


### Bug Fixes

* Set some variables ([#111](https://github.com/prefapp/tfm/issues/111)) ([f1613b0](https://github.com/prefapp/tfm/commit/f1613b086cb90df06f15bf2523ac155e8149777a))

## [1.5.0](https://github.com/prefapp/tfm/compare/azure-aks-v1.4.1...azure-aks-v1.5.0) (2024-07-31)


### Features

* Change aks module to use official aks module ([#108](https://github.com/prefapp/tfm/issues/108)) ([93095a4](https://github.com/prefapp/tfm/commit/93095a48bc9f9220e2da8f993891a1d587795c1e))

## [1.4.1](https://github.com/prefapp/tfm/compare/azure-aks-v1.4.0...azure-aks-v1.4.1) (2024-01-25)


### Bug Fixes

* Revert ([#74](https://github.com/prefapp/tfm/issues/74)) ([926f515](https://github.com/prefapp/tfm/commit/926f515986bbcfa7951a6aba2e92dd23900e4aac))

## [1.4.0](https://github.com/prefapp/tfm/compare/azure-aks-v1.3.0...azure-aks-v1.4.0) (2024-01-25)


### Features

* Skip certain tags via lifecycle on some modules ([#72](https://github.com/prefapp/tfm/issues/72)) ([0e7211b](https://github.com/prefapp/tfm/commit/0e7211b7a36efe9cdbdbf6a751c198c0f2216ae5))

## [1.3.0](https://github.com/prefapp/tfm/compare/azure-aks-v1.2.0...azure-aks-v1.3.0) (2024-01-25)


### Features

* Set a null some network_profile variables ([#69](https://github.com/prefapp/tfm/issues/69)) ([1bdb182](https://github.com/prefapp/tfm/commit/1bdb182fd2a41ba3ead37e1670c50e37846a2777))

## [1.2.0](https://github.com/prefapp/tfm/compare/azure-aks-v1.1.0...azure-aks-v1.2.0) (2023-12-19)


### Features

* Update README.md ([#62](https://github.com/prefapp/tfm/issues/62)) ([302440a](https://github.com/prefapp/tfm/commit/302440a79ea0e4883b6583e3540deac7bac6c307))

## [1.1.0](https://github.com/prefapp/tfm/compare/azure-aks-v1.0.0...azure-aks-v1.1.0) (2023-12-15)


### Features

* Deploy release ([#37](https://github.com/prefapp/tfm/issues/37)) ([fba2614](https://github.com/prefapp/tfm/commit/fba2614fb284cf9d960be53c7c123ceaf08cecfa))
