# 素材来源

- `tools/build_character_models.py` 定义主角和五种怪兽的几何与材质，`models/` 中的六个 GLB 是游戏运行时模型。四肢沿局部 Y 轴按单位长度建模，由 `scripts/FighterRig.gd` 通过 `joint__` 节点匹配关节间距。
- `models_source/character_models.blend` 目前保留上一版。要从脚本重建 Blender 工程和六个 GLB，在项目根目录运行 `blender --background --factory-startup --python tools/build_character_models.py`，随后在 Godot 重新导入模型。此操作会覆盖现有工程和模型。
- `generated/` 中的三张场景背景沿用项目原型。
- `models/star_gate/` 存放四名新伙伴和十二种新怪物的 GLB。运行 `blender --background --factory-startup --python tools/build_star_gate_models.py` 可重建这个子目录的模型。
- `generated/star_gate/portrait0.png` 至 `portrait4.png` 是从游戏模型用相同正交机位渲染的选人半身像。
- `generated/star_gate/` 存放技能母图、卡面、概念图和第 4 至第 9 章的背景。编号对应[生图提示词包](../docs/star-gate-prompts.md)。
- `fonts/StarGateUI.otf` 是 Noto Sans CJK SC 2.004 的游戏界面字形子集，按 SIL Open Font License 1.1 分发。版权和许可证见[字体许可](fonts/OFL.txt)，原始字体见 [Noto CJK](https://github.com/notofonts/noto-cjk/tree/Sans2.004)。
- `kenney/audio/` 的光线、就绪和拾取音效，以及 `kenney/particles/` 中的特效纹理沿用原型随附的 Kenney 资源。许可见各子目录中的 `License.txt` 和 `SmokeLicense.txt`。
- 游戏中的角色骨骼姿势由 `scripts/FighterRig.gd` 驱动。挥动、打击、落地和蓄力音效由 `scripts/AudioManager.gd` 合成。
