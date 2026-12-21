# 第三方声明

项目代码使用 [Apache-2.0](LICENSE)，自有美术和文档使用 [CC BY 4.0](LICENSE-ASSETS.md)。以下组件保留各自的版权和许可。

## Noto Sans CJK SC 字体

© 2014–2021 Adobe (http://www.adobe.com/). Noto is a trademark of Google Inc.

- 上游为 [Noto CJK](https://github.com/notofonts/noto-cjk)，本仓库分发简体中文 Regular 和 Bold 2.004 的子集。版本和版权来自字体自身的名称表及 CFF 声明。
- 字体源自 Debian 的 [fonts-noto-cjk](https://packages.debian.org/fonts-noto-cjk) 包。该包的上游文件说明另列 Copyright 2010–2012 Google Corporation。仓库仅收录字体子集，未收录 Debian 打包脚本。
- 两份字体随附 [SIL Open Font License 1.1 全文](assets/NOTO-LICENSE.txt)。再分发字体时请同时提供版权声明和该许可。制作子集的步骤见[素材手册](docs/assets.md)。

## Godot Engine

游戏使用 [Godot Engine](https://godotengine.org/) 运行。引擎依照 [MIT 许可](https://godotengine.org/license/) 提供。仓库源码不包含引擎可执行文件或导出模板。运行时可以在家长设置中查看当前引擎随附的版权和许可文本。

导出 Android 或 Web 版本时，导出模板会带入引擎及其依赖。分发者应保留所使用版本的引擎许可与适用的第三方声明。可以查阅 [Godot 许可说明](https://docs.godotengine.org/en/stable/about/complying_with_licenses.html) 和相应版本的 [COPYRIGHT.txt](https://github.com/godotengine/godot/blob/master/COPYRIGHT.txt)。如改用自定义模板，需一并检查所增删的组件。

## 可选的素材制作工具

重建素材可使用 [fontTools](https://github.com/fonttools/fonttools)、[Pillow](https://github.com/python-pillow/Pillow)、[Playwright for Python](https://github.com/microsoft/playwright-python) 与 [Chromium](https://www.chromium.org/)。这些工具由开发者另行安装，仓库未捆绑其代码或二进制文件。使用现有图集和字体运行游戏无需安装这些工具。
