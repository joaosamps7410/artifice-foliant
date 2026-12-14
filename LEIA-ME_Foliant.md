# Foliant 1.3.1 · Artifice Studio Tools

Free. Formerly called **Forest Hue**. https://artificestudio.com.br/plugins

---

## English

**What it does:** adjusts hue, translucency, translucency saturation and translucency gamma of leaf and flower materials, by material group, for Corona and V-Ray. It works with Forest Pack, Chaos Scatter, Corona Scatter, RailClone, Corona Proxy, V-Ray Proxy and regular meshes.

**Install:** drag `Foliant.mzp` into the 3ds Max viewport (or *Scripting > Run Script*). The Foliant button appears on the **Artifice Studio Tools** toolbar. You can also add it to any toolbar: *Customize > Customize User Interface > category Artifice Studio Tools*.

**Use:**
1. Select the Forest, scatter, proxy or tree and click **Pick selection**. A group is created with its leaf and flower materials. The look doesn't change yet.
2. Click the group in the list and move the sliders. The changes show live, also in the Interactive render.
3. Double-click a group to rename it. Right-click: rename, select in scene, add selection, merge with another group, reset, remove.
4. **Remove group** returns the materials exactly to the original.

**Material names:** Foliant finds materials by name: leaf, leaves, folha, folhagem, foliage, hoja, hojas, follaje, лист, листья, листва / petal, pétala, pétalo, flower, flor, blossom, лепесток, цветок, цветы. "flor" doesn't count inside floresta or florero.

**Language:** EN · PT · ES · RU, using the button at the bottom right. The first time, Foliant follows the 3ds Max or Windows language. The choice is saved in `<plugcfg>\Foliant.ini`.

**Updates:** once a day, in the background, Foliant checks whether there is a new version. If there is, the footer shows "New version x available ↗" in amber, and clicking it opens the download page. The ↻ button checks right away. Offline, nothing happens.

**Compatibility with Forest Hue:** groups and adjustments made with Forest Hue show up in Foliant and can be removed. The old Forest Hue button now opens Foliant.

**Uninstall:** delete these, then restart 3ds Max:
- `<user scripts>\Foliant\`
- `<user scripts>\ArtificeStudioTools\tools\Foliant.tool.json`, `Foliant_icon.png`, `Foliant_icon@2x.png`
- `<user icons>\Dark\Foliant\` and `<user icons>\Light\Foliant\`
- `<usermacros>\Artifice Studio Tools-Foliant.mcr` and `Artifice Studio Tools-ForestHue.mcr`
- `<plugcfg>\Foliant.ini`

Requires 3ds Max 2022 or newer. Tested on 3ds Max 2024.

---

## Português

**O que faz:** ajusta hue, translucência, saturação e gamma da translucência dos materiais de folha e flor, por grupo de material, no Corona e no V-Ray. Funciona com Forest Pack, Chaos Scatter, Corona Scatter, RailClone, Corona Proxy, V-Ray Proxy e malha comum.

**Instalar:** arraste o `Foliant.mzp` para a viewport do 3ds Max (ou *Scripting > Run Script*). O botão do Foliant aparece na barra **Artifice Studio Tools**. Também dá para pôr o botão em qualquer toolbar: *Customize > Customize User Interface > categoria Artifice Studio Tools*.

**Usar:**
1. Selecione o Forest, scatter, proxy ou árvore e clique em **Pegar seleção**. Isso cria um grupo com os materiais de folha e flor, sem mudar a aparência.
2. Clique no grupo na lista e mexa nos sliders. A mudança aparece ao vivo, inclusive no render interativo.
3. Duplo clique renomeia o grupo. Clique direito: renomear, selecionar na cena, adicionar seleção, juntar com outro grupo, reset e remover.
4. **Remover grupo** devolve os materiais exatamente ao original.

**Nomes dos materiais:** o Foliant acha os materiais pelo nome (lista na seção em inglês). "flor" não conta dentro de floresta nem de florero.

**Idioma:** EN · PT · ES · RU, no botão do canto de baixo à direita. Na primeira vez, segue o idioma do 3ds Max ou do Windows. A escolha fica em `<plugcfg>\Foliant.ini`.

**Atualização:** uma vez por dia, em segundo plano, o Foliant vê se há versão nova. Se houver, o rodapé mostra "Nova versão x disponível ↗" em âmbar, e o clique abre a página de download. O botão ↻ procura na hora. Sem internet, nada acontece.

**Compatível com o Forest Hue:** grupos e ajustes feitos com o Forest Hue aparecem no Foliant e podem ser removidos. O botão antigo do Forest Hue passa a abrir o Foliant.

**Desinstalar:** apague os arquivos listados na seção em inglês e reabra o 3ds Max.

Requer 3ds Max 2022 ou mais novo. Testado no 3ds Max 2024.

---

## Español

Ajusta hue, translucidez, saturación y gamma de la translucidez de los materiales de hojas y flores, por grupo de material (Corona y V-Ray). **Instalar:** arrastra `Foliant.mzp` al viewport; el botón aparece en la barra Artifice Studio Tools. **Usar:** selecciona el Forest, scatter, proxy o árbol, haz clic en **Tomar selección**, elige el grupo en la lista y mueve los sliders. **Quitar grupo** devuelve los materiales al original. Idioma con el botón de abajo a la derecha. Si hay una versión nueva, el pie de la ventana avisa; ↻ busca actualización al momento.

## Русский

Настраивает оттенок, просвечивание, насыщенность и гамму просвечивания материалов листьев и цветов по группам материалов (Corona и V-Ray). **Установка:** перетащите `Foliant.mzp` во вьюпорт; кнопка появится на панели Artifice Studio Tools. **Работа:** выделите Forest, scatter, прокси или дерево, нажмите **«Взять выделение»**, выберите группу в списке и двигайте ползунки. **«Удалить группу»** возвращает материалы к исходным. Язык переключается кнопкой внизу справа. О новой версии сообщает нижняя строка окна; ↻ проверяет обновления сразу.
