# Changelog

## [1.8.0](https://github.com/prefapp/tfm/compare/aws-eks-v1.7.1...aws-eks-v1.8.0) (2026-12-22)


### Features

* **aws-eks:** allow restricting the public API endpoint to a list of CIDR blocks ([#1536](https://github.com/prefapp/tfm/issues/1536)) ([93e0dab](https://github.com/prefapp/tfm/commit/93e0dabf60f373ac76801c38b198bcf30ba57e3e))

## [1.7.1](https://github.com/prefapp/tfm/compare/aws-eks-v1.7.0...aws-eks-v1.7.1) (2026-11-19)


### Bug Fixes

* **aws-eks:** stop attaching AmazonSSMManagedInstanceCore to the Karpenter node role ([#1481](https://github.com/prefapp/tfm/issues/1481)) ([c04d6fd](https://github.com/prefapp/tfm/commit/c04d6fdbdcdab166d66a80cb020a3b3e0e059283))

## [1.7.0](https://github.com/prefapp/tfm/compare/aws-eks-v1.6.0...aws-eks-v1.7.0) (2026-11-19)


### Features

* **aws-eks:** make Karpenter node role extra policies configurable ([#1479](https://github.com/prefapp/tfm/issues/1479)) ([bf17fb6](https://github.com/prefapp/tfm/commit/bf17fb66746c0d509e11b82de06983a4daba3f1b))

## [1.6.0](https://github.com/prefapp/tfm/compare/aws-eks-v1.5.6...aws-eks-v1.6.0) (2026-11-12)


### Features

* add option for setup argocd and backstage firestartr roles ([#1452](https://github.com/prefapp/tfm/issues/1452)) ([a71f767](https://github.com/prefapp/tfm/commit/a71f76740db3f8a26605fad1c0da9a2b4b117190))

## [1.5.6](https://github.com/prefapp/tfm/compare/aws-eks-v1.5.5...aws-eks-v1.5.6) (2026-10-21)


### Bug Fixes

* **aws-eks:** add before-compute as true in addon default value ([#1458](https://github.com/prefapp/tfm/issues/1458)) ([4e5c2bf](https://github.com/prefapp/tfm/commit/4e5c2bf3cff685e1f851b948d347da925c16c695))

## [1.5.5](https://github.com/prefapp/tfm/compare/aws-eks-v1.5.4...aws-eks-v1.5.5) (2026-07-20)


### Bug Fixes

* **aws-eks:** add support of inline policy of karpenter controller ([#1342](https://github.com/prefapp/tfm/issues/1342)) ([040461c](https://github.com/prefapp/tfm/commit/040461cdc453437234251b90754f89194d2246db))

## [1.5.4](https://github.com/prefapp/tfm/compare/aws-eks-v1.5.3...aws-eks-v1.5.4) (2026-07-17)


### Bug Fixes

* **aws-eks:** add by default the addon eks-pod-indentity-agent ([#1339](https://github.com/prefapp/tfm/issues/1339)) ([06e9ab8](https://github.com/prefapp/tfm/commit/06e9ab8232ecb60b9fa17d2a12bfd5207db85545))

## [1.5.3](https://github.com/prefapp/tfm/compare/aws-eks-v1.5.2...aws-eks-v1.5.3) (2026-07-17)


### Bug Fixes

* **aws-eks:** set the default name os karpenter namespace ([#1337](https://github.com/prefapp/tfm/issues/1337)) ([913a11c](https://github.com/prefapp/tfm/commit/913a11c032a0d906f3f598ba6edbb3fd354c6915))

## [1.5.2](https://github.com/prefapp/tfm/compare/aws-eks-v1.5.1...aws-eks-v1.5.2) (2026-07-17)


### Bug Fixes

* **aws-eks:** support set name of service account karpenter controller ([#1335](https://github.com/prefapp/tfm/issues/1335)) ([78f499d](https://github.com/prefapp/tfm/commit/78f499d43d5497816470fa71cc799b1173913e9f))

## [1.5.1](https://github.com/prefapp/tfm/compare/aws-eks-v1.5.0...aws-eks-v1.5.1) (2026-06-08)


### Bug Fixes

* **aws-eks:** modify default value for cluster-encryption-config ([#1288](https://github.com/prefapp/tfm/issues/1288)) ([f2071ad](https://github.com/prefapp/tfm/commit/f2071adcfce564464d1553cc6b1f2b7817dd8d21))

## [1.5.0](https://github.com/prefapp/tfm/compare/aws-eks-v1.4.0...aws-eks-v1.5.0) (2026-06-05)


### Features

* **aws-eks:** update aws provider to version 6 ([#1269](https://github.com/prefapp/tfm/issues/1269)) ([0e73e7c](https://github.com/prefapp/tfm/commit/0e73e7cf039e829865f92c7f9acf9e8d54d963d5))

## [1.4.0](https://github.com/prefapp/tfm/compare/aws-eks-v1.3.1...aws-eks-v1.4.0) (2025-12-16)


### Features

* **aws-eks:** added cloudwatch_log_group_class and option for disable cloudwatch ([#780](https://github.com/prefapp/tfm/issues/780)) ([c6e6d11](https://github.com/prefapp/tfm/commit/c6e6d113c9cc8f3ba79996ff52c9e4d9e70984d7))

## [1.3.1](https://github.com/prefapp/tfm/compare/aws-eks-v1.3.0...aws-eks-v1.3.1) (2025-12-11)


### Bug Fixes

* **aws-eks:** update doc config ([#775](https://github.com/prefapp/tfm/issues/775)) ([ee43ca1](https://github.com/prefapp/tfm/commit/ee43ca13c959971b29adf6f09bd81674cc58ba43))

## [1.3.0](https://github.com/prefapp/tfm/compare/aws-eks-v1.2.7...aws-eks-v1.3.0) (2025-12-11)


### Features

* add karpenter ([#746](https://github.com/prefapp/tfm/issues/746)) ([591ef8a](https://github.com/prefapp/tfm/commit/591ef8a33b49b5f619a9fdfe87ec4a2abfc59745))

## [1.2.7](https://github.com/prefapp/tfm/compare/aws-eks-v1.2.6...aws-eks-v1.2.7) (2025-11-11)


### Bug Fixes

* **aws-eks:** remove extra depends-on from iam ([c7b1058](https://github.com/prefapp/tfm/commit/c7b105832f30a0bb844339b3d0971ede714eb5ab))

## [1.2.6](https://github.com/prefapp/tfm/compare/aws-eks-v1.2.5...aws-eks-v1.2.6) (2025-08-25)


### Bug Fixes

* aws-eks subnet_tags description ([#708](https://github.com/prefapp/tfm/issues/708)) ([f3b09fe](https://github.com/prefapp/tfm/commit/f3b09fea44d05aebf9598ca83b5b5b9637e464f1))

## [1.2.5](https://github.com/prefapp/tfm/compare/aws-eks-v1.2.4...aws-eks-v1.2.5) (2025-08-22)


### Bug Fixes

* aws-eks cluster addons default ([#706](https://github.com/prefapp/tfm/issues/706)) ([1f72b5b](https://github.com/prefapp/tfm/commit/1f72b5ba972b8023fdce973579aac11ada2dd70c))

## [1.2.4](https://github.com/prefapp/tfm/compare/aws-eks-v1.2.3...aws-eks-v1.2.4) (2025-08-22)


### Bug Fixes

* aws-eks addons output ([#704](https://github.com/prefapp/tfm/issues/704)) ([5a6108c](https://github.com/prefapp/tfm/commit/5a6108c11b3b5f10db830a7a842064a1ddb914d2))

## [1.2.3](https://github.com/prefapp/tfm/compare/aws-eks-v1.2.2...aws-eks-v1.2.3) (2025-08-20)


### Bug Fixes

* update aws eks alb policy ([#701](https://github.com/prefapp/tfm/issues/701)) ([e16a443](https://github.com/prefapp/tfm/commit/e16a443bd206ac76055f754404038a2e7fb38588))

## [1.2.2](https://github.com/prefapp/tfm/compare/aws-eks-v1.2.1...aws-eks-v1.2.2) (2025-07-23)


### Bug Fixes

* modify addons configuration_values structure ([#684](https://github.com/prefapp/tfm/issues/684)) ([d166716](https://github.com/prefapp/tfm/commit/d1667165b5339c512cf81fe37c4d92840339af45))

## [1.2.1](https://github.com/prefapp/tfm/compare/aws-eks-v1.2.0...aws-eks-v1.2.1) (2025-06-10)


### Bug Fixes

* add cluster_security_group_additional_rules ([#668](https://github.com/prefapp/tfm/issues/668)) ([4de1b06](https://github.com/prefapp/tfm/commit/4de1b064359590d9a0a21e2098f940a418fcd6ae))
* aws-eks subnet vpc tags ([#665](https://github.com/prefapp/tfm/issues/665)) ([4381b2a](https://github.com/prefapp/tfm/commit/4381b2acf036d2ced8af795b47302fa4c782796a))

## [1.2.0](https://github.com/prefapp/tfm/compare/aws-eks-v1.1.1...aws-eks-v1.2.0) (2025-05-28)


### Features

* Add VPC selection based on tag ([abbd24b](https://github.com/prefapp/tfm/commit/abbd24bf58c022f565f03a166a15978e3358ed68))

## [1.1.1](https://github.com/prefapp/tfm/compare/aws-eks-v1.1.0...aws-eks-v1.1.1) (2025-04-24)


### Bug Fixes

* Update role_assignment.tf ([7592841](https://github.com/prefapp/tfm/commit/75928419415d74de12d2d38a602df7aa703c860e))

## [1.1.0](https://github.com/prefapp/tfm/compare/aws-eks-v1.0.5...aws-eks-v1.1.0) (2025-04-24)


### Features

* Update README.md ([a7dfb55](https://github.com/prefapp/tfm/commit/a7dfb55b83447cf3ef08d168ab756e791f322e7a))

## [1.0.5](https://github.com/prefapp/tfm/compare/aws-eks-v1.0.4...aws-eks-v1.0.5) (2025-04-01)


### Bug Fixes

* update aws-eks external-dns policy ([#493](https://github.com/prefapp/tfm/issues/493)) ([3ca2c98](https://github.com/prefapp/tfm/commit/3ca2c988b78ae877ba0a1f7b18e9555b22a37866))

## [1.0.4](https://github.com/prefapp/tfm/compare/aws-eks-v1.0.3...aws-eks-v1.0.4) (2025-03-27)


### Bug Fixes

* update iam alb policy ([#487](https://github.com/prefapp/tfm/issues/487)) ([acaf02d](https://github.com/prefapp/tfm/commit/acaf02d0817e0f2e4f8060a1b2336238617364de))

## [1.0.3](https://github.com/prefapp/tfm/compare/aws-eks-v1.0.2...aws-eks-v1.0.3) (2025-03-19)


### Bug Fixes

* desired_size field ([#483](https://github.com/prefapp/tfm/issues/483)) ([239d2c0](https://github.com/prefapp/tfm/commit/239d2c0ad65e071eeb989fa3a60731bbcf1fb4a4))

## [1.0.2](https://github.com/prefapp/tfm/compare/aws-eks-v1.0.1...aws-eks-v1.0.2) (2025-03-19)


### Bug Fixes

* delete manage_aws_auth_configmap field ([#479](https://github.com/prefapp/tfm/issues/479)) ([13f000b](https://github.com/prefapp/tfm/commit/13f000b0bb881e53eccf91355c2dfc8d39447b2c))

## [1.0.1](https://github.com/prefapp/tfm/compare/aws-eks-v1.0.0...aws-eks-v1.0.1) (2025-03-18)


### Bug Fixes

* redundant enable_prefix_delegation ([#476](https://github.com/prefapp/tfm/issues/476)) ([e0ecc52](https://github.com/prefapp/tfm/commit/e0ecc5207dcb45fc114c6424513e344e120c4215))

## [1.0.0](https://github.com/prefapp/tfm/compare/aws-eks-v0.4.0...aws-eks-v1.0.0) (2025-03-13)


### ⚠ BREAKING CHANGES

* create_iam_role, iam_role_arn, cluster_addons and access_entries

### Features

* create_iam_role, iam_role_arn, cluster_addons and access_entries ([42d1495](https://github.com/prefapp/tfm/commit/42d14955944256c2e68bb0ab00ebcbfa432564fd))

## [0.4.0](https://github.com/prefapp/tfm/compare/aws-eks-v0.3.0...aws-eks-v0.4.0) (2025-01-27)


### Features

* update alb policy ([#419](https://github.com/prefapp/tfm/issues/419)) ([1c28f68](https://github.com/prefapp/tfm/commit/1c28f68674ff4b49d0f5f6dbbadc7a2fc2501ba4))
* update eks module to v20.33.1 ([1c0abc0](https://github.com/prefapp/tfm/commit/1c0abc014a3e89bf3de3ec780a7871d6c4b7ddab))

## [0.3.0](https://github.com/prefapp/tfm/compare/aws-eks-v0.2.0...aws-eks-v0.3.0) (2024-02-19)


### Features

* Update alb policy to versions 2.7.0 aws-load-balancer-controller ([#81](https://github.com/prefapp/tfm/issues/81)) ([2d237e9](https://github.com/prefapp/tfm/commit/2d237e9c4d1d0dbbc03ed9bf08d153faf360147b))

## [0.2.0](https://github.com/prefapp/tfm/compare/aws-eks-v0.1.0...aws-eks-v0.2.0) (2023-12-19)


### Features

* Update README.md ([#62](https://github.com/prefapp/tfm/issues/62)) ([302440a](https://github.com/prefapp/tfm/commit/302440a79ea0e4883b6583e3540deac7bac6c307))

## 0.1.0 (2023-11-29)


### ⚠ BREAKING CHANGES

* update aws eks doc ([#56](https://github.com/prefapp/tfm/issues/56))
* add eks module ([#51](https://github.com/prefapp/tfm/issues/51))

### Features

* add eks module ([#51](https://github.com/prefapp/tfm/issues/51)) ([549216c](https://github.com/prefapp/tfm/commit/549216ccb21376f8c029c746d70c4f9170c626da))
* Deploy release ([#37](https://github.com/prefapp/tfm/issues/37)) ([fba2614](https://github.com/prefapp/tfm/commit/fba2614fb284cf9d960be53c7c123ceaf08cecfa))
* update aws eks doc ([#56](https://github.com/prefapp/tfm/issues/56)) ([010bc3e](https://github.com/prefapp/tfm/commit/010bc3ef855c39dc58d26a7c103368f660b8d061))
