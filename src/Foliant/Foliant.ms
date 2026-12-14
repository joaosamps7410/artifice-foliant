/*
	Foliant v1.3.1  ·  Artifice Studio Tools  (antes chamado Forest Hue)
	Compatível com cenas do Forest Hue: os nomes internos (ArtFH_*, atributo "ArtificeForestHueGroup",
	mapas "ArtFH_folhas"/"ArtFH_flores", appData) não mudaram, então grupos e ajustes feitos com o
	Forest Hue aparecem no Foliant e o Remover tira tudo.
	Hue, força, saturação e gamma da translucência das folhas e flores, para Corona e V-Ray.
	Grátis. https://artificestudio.com.br/plugins

	Como funciona
	- "Pegar seleção" lê o que está selecionado (Forest Pack, Chaos Scatter, Corona Scatter,
	  RailClone, Corona Proxy, V-Ray Proxy ou malha comum) e cria um grupo com os materiais de
	  folha/flor que ainda não estão em nenhum grupo. O grupo é por material; o objeto só serve
	  para achar os materiais. A aparência não muda: só o número do grupo vai para o appData.
	- A lista mostra os grupos; clicar num grupo põe os valores dele nos sliders, e os sliders,
	  o Reset e o Remover passam a agir só nele. A lista é refeita varrendo a cena ao abrir.
	- Os sliders ficam travados até ter um grupo escolhido. O Color Correction só entra no
	  material quando o primeiro slider sai do valor atual (num registro de undo "Foliant").
	- Acha os materiais pelo nome (leaf, leaves, folha, folhas, folhagem, foliage, hoja, hojas,
	  follaje, лист, листья, листва / petal, pétala, pétalo, flower, flor, blossom, лепесток,
	  цветок, цветы) e confere se têm translucência. "flor" não vale em floresta/florero.
	- Idiomas: EN, PT, ES, RU (botão no rodapé, guardado em <plugcfg>\Foliant.ini).
	- Atualização: uma vez por dia, em segundo plano, lê o version.json do repositório (ArtFH_UpdUrlJson);
	  com versão nova o rodapé avisa em âmbar e o clique abre a página de download. Botão ↻ procura na hora.
	- Hue: põe um mapa Color Correction nativo do 3ds Max no slot de diffuse e no de
	  translucência. Nada é apagado: Remover devolve o mapa (ou a cor) original.
	- Translucência: muda a fração (Corona) ou o ganho do Color Correction da translucência
	  (VRay2SidedMtl). O valor original fica guardado no material.
	- Saturação e Gamma: só no Color Correction da translucência (o diffuse não muda).
	  Gamma usa o modo Advanced do Color Correction (gammaRGB); a Força do VRay2Sided usa o
	  gainRGB do mesmo nó, são campos separados. Quando a translucência é só uma cor, o mapa
	  do diffuse entra no Color Correction da translucência enquanto Saturação ou Gamma
	  estiverem fora do padrão (como se faz à mão), e sai quando os dois voltam ao padrão.
	- Folha/flor sem translucência (conversão errada): o botão "Criar translucência a partir
	  do diffuse" liga a translucência com o diffuse num Color Correction marcado. Remover
	  devolve o material exatamente como era.
	- Mudar um material muda todos os objetos e instâncias que usam esse material.

	Nomes de propriedades dos materiais Corona/V-Ray ficam nas listas abaixo
	(ArtFH_DiffuseSets e ArtFH_analyze). Se uma versão nova do renderizador mudar
	um nome, é só ajustar aqui.
*/

global ArtFH_Version = "1.3.1"

---------------------------------------------------------------- idiomas
-- 1 English, 2 Português, 3 Español, 4 Русский (mesma ordem e mesmo .ini por script do AeroCam).
-- Primeira abertura: idioma do 3ds Max (PTB) ou do Windows (pt, es, ru); o resto fica em inglês.
-- A escolha fica em <plugcfg>\Foliant.ini, seção [Foliant], chave lang.
global ArtFH_Lang = 1
global ArtFH_LangCodes = #("EN", "PT", "ES", "RU")
fn ArtFH_cfgFile = ((getDir #plugcfg) + "\\Foliant.ini")
fn ArtFH_detectLang =
(
	local ab = try (toUpper ((sysInfo.getMaxLanguage())[2] as string)) catch ("")
	if ab == "PTB" then 2
	else
	(
		-- o 3ds Max põe a cultura de interface do próprio processo no idioma dele (en-US no ENU),
		-- então o idioma do Windows vem da instalação e, se não for pt/es/ru, do formato regional
		local ci = dotNetClass "System.Globalization.CultureInfo"
		local r = 1
		for c in #(#inst, #region) while r == 1 do
		(
			local w = try (toLower (if c == #inst then ci.InstalledUICulture.TwoLetterISOLanguageName else ci.CurrentCulture.TwoLetterISOLanguageName)) catch ("en")
			r = case w of ("pt": 2; "es": 3; "ru": 4; default: 1)
		)
		r
	)
)
(
	local v = getINISetting (ArtFH_cfgFile()) "Foliant" "lang"
	local n = if v != "" then (v as integer) else undefined
	ArtFH_Lang = if n != undefined and n >= 1 and n <= 4 then n else ArtFH_detectLang()
)
fn ArtFH_setLang n =
(
	ArtFH_Lang = n
	try (setINISetting (ArtFH_cfgFile()) "Foliant" "lang" (n as string)) catch ()
)

-- textos: a chave é o texto em português; cada entrada é #(EN, PT, ES, RU)
global ArtFH_TrTab = Dictionary #string
fn ArtFH_tr pt en es ru = (PutDictValue ArtFH_TrTab pt #(en, pt, es, ru))
-- plurais: #(#(EN 1, EN n), #(PT 1, PT n), #(ES 1, ES n), #(RU 1, RU 2-4, RU 5+))
global ArtFH_PlTab = Dictionary #string
fn ArtFH_pl key en pt es ru = (PutDictValue ArtFH_PlTab key #(en, pt, es, ru))

fn ArtFH_T s = (if hasDictValue ArtFH_TrTab s then (GetDictValue ArtFH_TrTab s)[ArtFH_Lang] else s)
fn ArtFH_F s args =
(
	local t = ArtFH_T s
	for i = 1 to args.count do t = substituteString t ("{" + (i as string) + "}") (args[i] as string)
	t
)
-- forma do plural: russo tem três (1, 21, 31... / 2-4, 22-24... / 5-20, 25-30...)
fn ArtFH_plIdx n =
(
	if ArtFH_Lang == 4 then
	(
		local m10 = (mod n 10) as integer
		local m100 = (mod n 100) as integer
		if m10 == 1 and m100 != 11 then 1
		else if m10 >= 2 and m10 <= 4 and (m100 < 12 or m100 > 14) then 2
		else 3
	)
	else (if n == 1 then 1 else 2)
)
fn ArtFH_word n key = (if hasDictValue ArtFH_PlTab key then (GetDictValue ArtFH_PlTab key)[ArtFH_Lang][ArtFH_plIdx n] else key)
fn ArtFH_N n key = ((n as string) + " " + (ArtFH_word n key))

-- janela
ArtFH_tr "Pegar seleção" "Pick selection" "Tomar selección" "Взять выделение"
ArtFH_tr "Criar translucência a partir do diffuse" "Create translucency from diffuse" "Crear translucidez desde el diffuse" "Создать просвечивание из diffuse"
ArtFH_tr "Criar translucência a partir do diffuse ({1})" "Create translucency from diffuse ({1})" "Crear translucidez desde el diffuse ({1})" "Создать просвечивание из diffuse ({1})"
ArtFH_tr "Reset do grupo" "Reset group" "Restablecer grupo" "Сбросить группу"
ArtFH_tr "Remover grupo" "Remove group" "Quitar grupo" "Удалить группу"
ArtFH_tr "Remover da seleção" "Remove from selection" "Quitar de la selección" "Убрать с выделенных"
ArtFH_tr "FOLHAS" "LEAVES" "HOJAS" "ЛИСТЬЯ"
ArtFH_tr "FLORES (PÉTALAS)" "FLOWERS (PETALS)" "FLORES (PÉTALOS)" "ЦВЕТЫ (ЛЕПЕСТКИ)"
ArtFH_tr "Hue (-180 a 180)" "Hue (-180 to 180)" "Hue (-180 a 180)" "Оттенок (-180…180)"
ArtFH_tr "Translucência (%)" "Translucency (%)" "Translucidez (%)" "Просвечивание (%)"
ArtFH_tr "Saturação da translucência" "Translucency saturation" "Saturación de la translucidez" "Насыщенность просвета"
ArtFH_tr "Gamma da translucência (+ luz)" "Translucency gamma (+ light)" "Gamma de la translucidez (+ luz)" "Гамма просвета (+ свет)"
ArtFH_tr "Foliant v{1} · grátis · Artifice Studio" "Foliant v{1} · free · Artifice Studio" "Foliant v{1} · gratis · Artifice Studio" "Foliant v{1} · бесплатно · Artifice Studio"
ArtFH_tr "Nenhum grupo ainda.\nSelecione objetos e clique em Pegar seleção." "No groups yet.\nSelect objects and click Pick selection." "Aún no hay grupos.\nSelecciona objetos y haz clic en Tomar selección." "Групп пока нет.\nВыделите объекты и нажмите «Взять выделение»."
ArtFH_tr "Conheça outros plugins da Artifice Studio" "Discover more plugins by Artifice Studio" "Conoce otros plugins de Artifice Studio" "Другие плагины Artifice Studio"
ArtFH_tr "AeroCam, Relumi e mais" "AeroCam, Relumi and more" "AeroCam, Relumi y más" "AeroCam, Relumi и другие"
ArtFH_tr "Grupo {1}" "Group {1}" "Grupo {1}" "Группа {1}"

-- dicas (tooltips)
ArtFH_tr "Abre artificestudio.com.br/plugins no navegador." "Opens artificestudio.com.br/plugins in your browser." "Abre artificestudio.com.br/plugins en el navegador." "Открывает artificestudio.com.br/plugins в браузере."
ArtFH_tr "Idioma: clique para trocar (EN · PT · ES · RU)." "Language: click to switch (EN · PT · ES · RU)." "Idioma: haz clic para cambiar (EN · PT · ES · RU)." "Язык: щёлкните, чтобы сменить (EN · PT · ES · RU)."
ArtFH_tr "Cria um grupo com os materiais de folha e flor da seleção que ainda não estão em nenhum grupo.\nNão muda a aparência: os sliders é que aplicam, ao vivo, no grupo escolhido na lista." \
	"Creates a group with the leaf and flower materials in the selection that are not in a group yet.\nIt doesn't change the look: the sliders apply the changes, live, to the group chosen in the list." \
	"Crea un grupo con los materiales de hoja y flor de la selección que aún no están en ningún grupo.\nNo cambia el aspecto: los sliders aplican los cambios, en vivo, al grupo elegido en la lista." \
	"Создаёт группу из материалов листьев и цветов в выделении, которые ещё не входят ни в одну группу.\nВид не меняется: изменения вживую применяют ползунки к группе, выбранной в списке."
ArtFH_tr "Clique num grupo para os sliders, o Reset e o Remover agirem só nele.\nDuplo clique renomeia. Clique direito: renomear, selecionar na cena, adicionar a seleção, juntar com outro grupo, reset e remover.\nO grupo é por material: se dois objetos usam o mesmo material, ajustar um ajusta o outro." \
	"Click a group so the sliders, Reset and Remove act only on it.\nDouble-click renames. Right-click: rename, select in scene, add selection, merge with another group, reset and remove.\nGroups are per material: if two objects use the same material, adjusting one adjusts the other." \
	"Haz clic en un grupo para que los sliders, Restablecer y Quitar actúen solo sobre él.\nDoble clic para renombrar. Clic derecho: renombrar, seleccionar en la escena, añadir la selección, unir con otro grupo, restablecer y quitar.\nEl grupo es por material: si dos objetos usan el mismo material, ajustar uno ajusta el otro." \
	"Щёлкните группу, чтобы ползунки, сброс и удаление действовали только на неё.\nДвойной щелчок — переименовать. Правый щелчок: переименовать, выделить в сцене, добавить выделение, объединить с другой группой, сбросить и удалить.\nГруппа собирается по материалам: если два объекта используют один материал, изменение одного меняет и другой."
ArtFH_tr "Volta o grupo escolhido para hue 0, translucência 100%, saturação 0 e gamma 1.00 (mantém o Color Correction)." \
	"Sets the chosen group back to hue 0, translucency 100%, saturation 0 and gamma 1.00 (keeps the Color Correction)." \
	"Devuelve el grupo elegido a hue 0, translucidez 100%, saturación 0 y gamma 1.00 (mantiene el Color Correction)." \
	"Возвращает выбранной группе оттенок 0, просвечивание 100%, насыщенность 0 и гамму 1.00 (Color Correction остаётся)."
ArtFH_tr "Devolve os materiais do grupo escolhido ao original e tira o grupo da lista.\nSem grupo escolhido: tira o Foliant dos materiais da seleção." \
	"Restores the chosen group's materials to the original and removes the group from the list.\nWith no group chosen: removes Foliant from the selected objects' materials." \
	"Devuelve los materiales del grupo elegido al original y quita el grupo de la lista.\nSin grupo elegido: quita Foliant de los materiales de la selección." \
	"Возвращает материалы выбранной группы к исходным и убирает группу из списка.\nЕсли группа не выбрана: убирает Foliant с материалов выделенных объектов."
ArtFH_tr "Gira a cor do diffuse e da translucência. Arraste; duplo clique volta a 0." \
	"Rotates the color of the diffuse and the translucency. Drag; double-click goes back to 0." \
	"Gira el color del diffuse y de la translucidez. Arrastra; doble clic vuelve a 0." \
	"Сдвигает цвет diffuse и просвечивания. Тяните; двойной щелчок — обратно к 0."
ArtFH_tr "Quanto de luz atravessa a folha (fração/nível). Duplo clique volta a 100%." \
	"How much light passes through the leaf (fraction/level). Double-click goes back to 100%." \
	"Cuánta luz atraviesa la hoja (fracción/nivel). Doble clic vuelve a 100%." \
	"Сколько света проходит сквозь лист (fraction/level). Двойной щелчок — обратно к 100%."
ArtFH_tr "Só na translucência: acima de 0 a luz que atravessa a folha fica mais colorida. Duplo clique volta a 0." \
	"Translucency only: above 0 the light passing through the leaf gets more colorful. Double-click goes back to 0." \
	"Solo en la translucidez: por encima de 0 la luz que atraviesa la hoja es más colorida. Doble clic vuelve a 0." \
	"Только просвечивание: выше 0 свет, проходящий сквозь лист, насыщеннее. Двойной щелчок — обратно к 0."
ArtFH_tr "Só na translucência: acima de 1.00 o mapa clareia e a luz que atravessa fica mais forte; abaixo de 1.00 escurece. Duplo clique volta a 1.00." \
	"Translucency only: above 1.00 the map gets lighter and more light passes through; below 1.00 it gets darker. Double-click goes back to 1.00." \
	"Solo en la translucidez: por encima de 1.00 el mapa se aclara y pasa más luz; por debajo de 1.00 se oscurece. Doble clic vuelve a 1.00." \
	"Только просвечивание: выше 1.00 карта светлеет и света проходит больше; ниже 1.00 темнеет. Двойной щелчок — обратно к 1.00."
ArtFH_tr "Liga a translucência destes materiais usando o diffuse. Remover desfaz." \
	"Turns on translucency for these materials using the diffuse. Remove undoes it." \
	"Activa la translucidez de estos materiales usando el diffuse. Quitar lo deshace." \
	"Включает просвечивание этих материалов по diffuse. «Удалить» отменяет."

-- menu do clique direito
ArtFH_tr "Renomear" "Rename" "Renombrar" "Переименовать"
ArtFH_tr "Selecionar na cena" "Select in scene" "Seleccionar en la escena" "Выделить в сцене"
ArtFH_tr "Adicionar seleção a este grupo" "Add selection to this group" "Añadir selección a este grupo" "Добавить выделение в группу"
ArtFH_tr "Juntar com" "Merge with" "Unir con" "Объединить с"

-- status
ArtFH_tr "Clique num grupo da lista para ajustar, ou selecione objetos e clique em Pegar seleção." \
	"Click a group in the list to adjust it, or select objects and click Pick selection." \
	"Haz clic en un grupo de la lista para ajustarlo, o selecciona objetos y haz clic en Tomar selección." \
	"Щёлкните группу в списке, чтобы настроить её, или выделите объекты и нажмите «Взять выделение»."
ArtFH_tr "Selecione um Forest, scatter, proxy ou árvore e clique em Pegar seleção." \
	"Select a Forest, scatter, proxy or tree and click Pick selection." \
	"Selecciona un Forest, scatter, proxy o árbol y haz clic en Tomar selección." \
	"Выделите Forest, scatter, прокси или дерево и нажмите «Взять выделение»."
ArtFH_tr "Nenhuma folha ou flor com translucência." "No leaves or flowers with translucency." "Ninguna hoja o flor con translucidez." "Нет листьев или цветов с просвечиванием."
ArtFH_tr "sem folhas nem flores" "no leaves or flowers" "sin hojas ni flores" "нет листьев и цветов"
ArtFH_tr " e " " and " " y " " и "
ArtFH_tr "Esses materiais já estão no grupo {1}." "These materials are already in group {1}." "Estos materiales ya están en el grupo {1}." "Эти материалы уже в группе {1}."
ArtFH_tr "Esses materiais já estão nos grupos {1}." "These materials are already in groups {1}." "Estos materiales ya están en los grupos {1}." "Эти материалы уже в группах {1}."
ArtFH_tr "Escolha um grupo na lista, ou selecione os objetos de onde quer tirar o Foliant." \
	"Choose a group in the list, or select the objects you want to remove Foliant from." \
	"Elige un grupo de la lista o selecciona los objetos de los que quieres quitar Foliant." \
	"Выберите группу в списке или выделите объекты, с которых нужно убрать Foliant."
ArtFH_tr "{1} removido. Os materiais voltaram ao original." "{1} removed. The materials are back to the original." "{1} quitado. Los materiales volvieron al original." "«{1}» удалена. Материалы вернулись к исходным."
ArtFH_tr "Removido. Os materiais voltaram ao original." "Removed. The materials are back to the original." "Quitado. Los materiales volvieron al original." "Удалено. Материалы вернулись к исходным."
ArtFH_tr "{1} com materiais de {2}." "{1} with materials from {2}." "{1} con materiales de {2}." "{1} с материалами группы «{2}»."
ArtFH_tr "Nenhum objeto visível usa os materiais de {1}." "No visible object uses the materials of {1}." "Ningún objeto visible usa los materiales de {1}." "Ни один видимый объект не использует материалы группы «{1}»."
ArtFH_tr "\nAtenção: {1} ({2})." "\nNote: {1} ({2})." "\nAtención: {1} ({2})." "\nВнимание: {1} ({2})."
ArtFH_tr "Selecione na cena os objetos cujos materiais devem entrar neste grupo." \
	"Select in the scene the objects whose materials should join this group." \
	"Selecciona en la escena los objetos cuyos materiales deben entrar en este grupo." \
	"Выделите в сцене объекты, материалы которых нужно добавить в группу."
ArtFH_tr "Nenhum material de folha ou flor com translucência na seleção." \
	"No leaf or flower material with translucency in the selection." \
	"Ningún material de hoja o flor con translucidez en la selección." \
	"В выделении нет материалов листьев или цветов с просвечиванием."
ArtFH_tr "Esses materiais já estão em {1}." "These materials are already in {1}." "Estos materiales ya están en {1}." "Эти материалы уже в группе «{1}»."
ArtFH_tr "{1} para {2}." "{1} to {2}." "{1} a {2}." "{1} в группу «{2}»."
ArtFH_tr "{1} foi juntado com {2}. Os materiais assumiram os valores de {2}." \
	"{1} was merged into {2}. The materials took the values of {2}." \
	"{1} se unió a {2}. Los materiales tomaron los valores de {2}." \
	"«{1}» объединена с «{2}». Материалы получили значения «{2}»."
ArtFH_tr "Nada selecionado. Selecione o Forest, scatter, proxy ou árvore que você quer ajustar." \
	"Nothing selected. Select the Forest, scatter, proxy or tree you want to adjust." \
	"Nada seleccionado. Selecciona el Forest, scatter, proxy o árbol que quieres ajustar." \
	"Ничего не выделено. Выделите Forest, scatter, прокси или дерево для настройки."
ArtFH_tr "Selecione o Forest, scatter, proxy ou árvore que você quer ajustar." \
	"Select the Forest, scatter, proxy or tree you want to adjust." \
	"Selecciona el Forest, scatter, proxy o árbol que quieres ajustar." \
	"Выделите Forest, scatter, прокси или дерево для настройки."
ArtFH_tr "Nenhum material translúcido de folha ou flor na seleção." \
	"No translucent leaf or flower material in the selection." \
	"Ningún material translúcido de hoja o flor en la selección." \
	"В выделении нет просвечивающих материалов листьев или цветов."
ArtFH_tr "Translucência criada em {1}." "Translucency created in {1}." "Translucidez creada en {1}." "Просвечивание создано: {1}."

-- aviso "nada encontrado"
ArtFH_tr "Nenhum material translúcido de folha ou flor foi encontrado na seleção." \
	"No translucent leaf or flower material was found in the selection." \
	"No se encontró ningún material translúcido de hoja o flor en la selección." \
	"В выделении не найдено просвечивающих материалов листьев или цветов."
ArtFH_tr "O que o Foliant viu:" "What Foliant found:" "Lo que Foliant encontró:" "Что нашёл Foliant:"
ArtFH_tr "• Os objetos selecionados não têm material aplicado." "• The selected objects have no material applied." "• Los objetos seleccionados no tienen material aplicado." "• У выделенных объектов нет материала."
ArtFH_tr "• {1} em {2}." "• {1} in {2}." "• {1} en {2}." "• Материалов: {3}, выделенных объектов: {4}."
ArtFH_tr "• Nenhum material tem leaf, folha, hoja, лист ou petal no nome. Renomeie o material da folha (ex.: Carvalho_Leaf) e tente de novo." \
	"• No material has leaf, folha, hoja, лист or petal in its name. Rename the leaf material (e.g. Oak_Leaf) and try again." \
	"• Ningún material tiene leaf, folha, hoja, лист o petal en el nombre. Renombra el material de la hoja (p. ej.: Roble_Leaf) e inténtalo de nuevo." \
	"• Ни в одном имени материала нет leaf, folha, hoja, лист или petal. Переименуйте материал листа (например, Oak_Leaf) и попробуйте снова."
ArtFH_tr "• {1}:" "• {1}:" "• {1}:" "• {1}:"
ArtFH_tr "  Para ligar a translucência usando o diffuse, clique em \"Criar translucência a partir do diffuse\" na janela do Foliant." \
	"  To turn on translucency using the diffuse, click \"Create translucency from diffuse\" in the Foliant window." \
	"  Para activar la translucidez usando el diffuse, haz clic en \"Crear translucidez desde el diffuse\" en la ventana de Foliant." \
	"  Чтобы включить просвечивание по diffuse, нажмите «Создать просвечивание из diffuse» в окне Foliant."
ArtFH_tr "  VRayMtl: o Foliant não cria a translucência nele; use o VRay2SidedMtl." \
	"  VRayMtl: Foliant doesn't create translucency on it; use VRay2SidedMtl." \
	"  VRayMtl: Foliant no crea la translucidez en él; usa VRay2SidedMtl." \
	"  VRayMtl: Foliant не создаёт в нём просвечивание; используйте VRay2SidedMtl."
ArtFH_tr "• {1}: tipo que esta versão não lê ({2}). Ela lê Corona Physical, Corona Legacy, VRayMtl e VRay2SidedMtl." \
	"• {1}: a type this version can't read ({2}). It reads Corona Physical, Corona Legacy, VRayMtl and VRay2SidedMtl." \
	"• {1}: tipo que esta versión no lee ({2}). Lee Corona Physical, Corona Legacy, VRayMtl y VRay2SidedMtl." \
	"• {1}: тип, который эта версия не читает ({2}). Поддерживаются Corona Physical, Corona Legacy, VRayMtl и VRay2SidedMtl."
ArtFH_tr "Dica: em Forest Pack, Chaos Scatter ou RailClone, selecione o próprio scatter, não a superfície." \
	"Tip: with Forest Pack, Chaos Scatter or RailClone, select the scatter itself, not the surface." \
	"Consejo: en Forest Pack, Chaos Scatter o RailClone, selecciona el propio scatter, no la superficie." \
	"Совет: для Forest Pack, Chaos Scatter и RailClone выделяйте сам scatter, а не поверхность."

-- plurais
ArtFH_pl "folha" #("leaf", "leaves") #("folha", "folhas") #("hoja", "hojas") #("лист", "листа", "листьев")
ArtFH_pl "flor" #("flower", "flowers") #("flor", "flores") #("flor", "flores") #("цветок", "цветка", "цветков")
ArtFH_pl "material" #("material", "materials") #("material", "materiais") #("material", "materiales") #("материал", "материала", "материалов")
ArtFH_pl "material de folha/flor" #("leaf/flower material", "leaf/flower materials") #("material de folha/flor", "materiais de folha/flor") #("material de hoja/flor", "materiales de hoja/flor") #("материал листа/цветка", "материала листа/цветка", "материалов листа/цветка")
ArtFH_pl "sem translucência" #("leaf/flower material without translucency", "leaf/flower materials without translucency") #("material de folha/flor sem translucência", "materiais de folha/flor sem translucência") #("material de hoja/flor sin translucidez", "materiales de hoja/flor sin translucidez") #("материал листа/цветка без просвечивания", "материала листа/цветка без просвечивания", "материалов листа/цветка без просвечивания")
ArtFH_pl "objeto selecionado" #("object selected", "objects selected") #("objeto selecionado", "objetos selecionados") #("objeto seleccionado", "objetos seleccionados") #("объект выделен", "объекта выделено", "объектов выделено")
ArtFH_pl "objetos selecionados (em)" #("selected object", "selected objects") #("objeto selecionado", "objetos selecionados") #("objeto seleccionado", "objetos seleccionados") #("выделенный объект", "выделенных объекта", "выделенных объектов")
ArtFH_pl "fora da seleção" #("object outside the selection also uses this material and changes too", "objects outside the selection also use this material and change too") #("objeto fora da seleção também usa esse material e muda junto", "objetos fora da seleção também usam esse material e mudam junto") #("objeto fuera de la selección también usa este material y cambia con él", "objetos fuera de la selección también usan este material y cambian con él") #("объект вне выделения тоже использует этот материал и изменится", "объекта вне выделения тоже используют этот материал и изменятся", "объектов вне выделения тоже используют этот материал и изменятся")
ArtFH_pl "material movido" #("material moved", "materials moved") #("material movido", "materiais movidos") #("material movido", "materiales movidos") #("материал перенесён", "материала перенесено", "материалов перенесено")

---------------------------------------------------------------- atualização
-- Mesmo padrão do AeroCam: no máximo uma vez por dia lê um version.json
-- ({"product": "Foliant", "version": "1.4", "url": "https://..."}) e, se a versão for mais nova,
-- o rodapé avisa e um clique abre a página de download. Aqui a leitura roda em segundo plano
-- (a janela não trava) e sem internet nada acontece. Guardado em Foliant.ini, seção [Update].
global ArtFH_UpdUrlJson = "https://raw.githubusercontent.com/joaosamps7410/artifice-foliant/main/version.json"
global ArtFH_UpdPage = "https://github.com/joaosamps7410/artifice-foliant/releases/latest"
global ArtFH_UpdVer = ""
global ArtFH_UpdLink = ""
global ArtFH_FetchCls = undefined

fn ArtFH_today =
(
	local d = 0
	try (d = ((dotNetClass "System.DateTime").UtcNow.ToOADate()) as integer) catch ()
	d
)

-- compara "1.10" com "1.9" número a número; > 0 se a for mais nova
fn ArtFH_cmpVer a b =
(
	local pa = filterString a "."
	local pb = filterString b "."
	local r = 0
	for i = 1 to (amax pa.count pb.count) while r == 0 do
	(
		local x = if i <= pa.count then (try (pa[i] as integer) catch (0)) else 0
		local y = if i <= pb.count then (try (pb[i] as integer) catch (0)) else 0
		if x == undefined do x = 0
		if y == undefined do y = 0
		r = x - y
	)
	r
)

-- baixa o texto numa thread do .NET; o MAXScript só lê State/Result (num timer da janela)
fn ArtFH_fetchClass =
(
	if ArtFH_FetchCls == undefined do
	(
		try
		(
			local src = "using System; using System.Net; using System.Threading;\n" + \
				"public class ArtFHFetch {\n" + \
				"  public static volatile int State = 0;\n" + \
				"  public static volatile string Result = null;\n" + \
				"  public static void Start(string url) {\n" + \
				"    if (State == 1) return;\n" + \
				"    State = 1; Result = null;\n" + \
				"    ThreadPool.QueueUserWorkItem(delegate(object o) {\n" + \
				"      try {\n" + \
				"        try { ServicePointManager.SecurityProtocol |= SecurityProtocolType.Tls12; } catch {}\n" + \
				"        WebClient wc = new WebClient();\n" + \
				"        wc.Headers.Add(\"User-Agent\", \"Foliant\");\n" + \
				"        wc.Headers.Add(\"Cache-Control\", \"no-cache\");\n" + \
				"        Result = wc.DownloadString(url);\n" + \
				"        State = 2;\n" + \
				"      } catch { State = 3; }\n" + \
				"    });\n" + \
				"  }\n" + \
				"}\n"
			local prov = dotNetObject "Microsoft.CSharp.CSharpCodeProvider"
			local pars = dotNetObject "System.CodeDom.Compiler.CompilerParameters"
			pars.GenerateInMemory = true
			pars.ReferencedAssemblies.Add "System.dll"
			local res = prov.CompileAssemblyFromSource pars #(src)
			if res.Errors.Count == 0 then ArtFH_FetchCls = dotNetClass (res.CompiledAssembly.GetType "ArtFHFetch")
			else format "Foliant: verificação de atualização não compilou (%).\n" (res.Errors.Item[0].ErrorText)
		)
		catch (format "Foliant: verificação de atualização (%).\n" (getCurrentException()))
	)
	ArtFH_FetchCls
)

fn ArtFH_needUpdCheck =
(
	local last = try ((getINISetting (ArtFH_cfgFile()) "Update" "checked") as integer) catch (undefined)
	last != ArtFH_today()
)

-- começa a leitura; false se nem deu para começar
fn ArtFH_startUpdCheck =
(
	local c = ArtFH_fetchClass()
	if c == undefined then false
	else
	(
		try (setINISetting (ArtFH_cfgFile()) "Update" "checked" (ArtFH_today() as string)) catch ()
		try (c.Start ArtFH_UpdUrlJson; true) catch (false)
	)
)

-- #wait, #ok ou #fail. Com #ok a versão e o link vão para o .ini.
fn ArtFH_pollUpdCheck =
(
	local c = ArtFH_FetchCls
	if c == undefined then #fail
	else
	(
		local st = try (c.State) catch (3)
		if st == 1 then #wait
		else if st != 2 then #fail
		else
		(
			local r = #fail
			try
			(
				local txt = c.Result
				local rx = dotNetClass "System.Text.RegularExpressions.Regex"
				local mv = rx.Match txt "\"version\"\\s*:\\s*\"([0-9.]+)\""
				local mu = rx.Match txt "\"url\"\\s*:\\s*\"(https://[^\"]+)\""
				if mv.Success do
				(
					local f = ArtFH_cfgFile()
					setINISetting f "Update" "latest" (mv.Groups.Item[1].Value)
					setINISetting f "Update" "url" (if mu.Success then mu.Groups.Item[1].Value else "")
					r = #ok
				)
			)
			catch ()
			r
		)
	)
)

-- confere o que está no .ini contra a versão deste arquivo
fn ArtFH_evalUpdate =
(
	local f = ArtFH_cfgFile()
	local latest = getINISetting f "Update" "latest"
	if latest != "" and (ArtFH_cmpVer latest ArtFH_Version) > 0 then
	(
		ArtFH_UpdVer = latest
		ArtFH_UpdLink = getINISetting f "Update" "url"
		if ArtFH_UpdLink == "" do ArtFH_UpdLink = ArtFH_UpdPage
	)
	else ArtFH_UpdVer = ""
	ArtFH_UpdVer
)

fn ArtFH_openUpdate = (if ArtFH_UpdLink != "" do try (shellLaunch ArtFH_UpdLink "") catch ())

-- textos da atualização
ArtFH_tr "Procurar atualização" "Check for updates" "Buscar actualización" "Проверить обновления"
ArtFH_tr "Nova versão {1} disponível ↗" "New version {1} available ↗" "Nueva versión {1} disponible ↗" "Доступна версия {1} ↗"
ArtFH_tr "Abre a página para baixar a versão nova." "Opens the download page for the new version." "Abre la página para descargar la nueva versión." "Открывает страницу загрузки новой версии."
ArtFH_tr "Procurando atualização..." "Checking for updates..." "Buscando actualización..." "Проверка обновлений..."
ArtFH_tr "Não deu para procurar atualização agora (sem internet?)." "Couldn't check for updates right now (no internet?)." "No se pudo buscar actualización ahora (¿sin internet?)." "Не удалось проверить обновления (нет интернета?)."
ArtFH_tr "Nova versão {1} disponível. Clique no rodapé para baixar." "New version {1} available. Click the footer to download." "Nueva versión {1} disponible. Haz clic en el pie para descargarla." "Доступна версия {1}. Щёлкните внизу окна, чтобы скачать."
ArtFH_tr "Você já tem a versão mais nova (v{1})." "You have the latest version (v{1})." "Ya tienes la versión más reciente (v{1})." "У вас последняя версия (v{1})."

-- "12 folhas, 3 flores carregadas" / "1 folha carregada, nenhuma flor", em cada idioma
fn ArtFH_loadedText nL nF =
(
	local parts = #()
	if nL > 0 do append parts (ArtFH_N nL "folha")
	if nF > 0 do append parts (ArtFH_N nF "flor")
	local both = if parts.count == 2 then (parts[1] + ", " + parts[2]) else if parts.count == 1 then parts[1] else ""
	case ArtFH_Lang of
	(
		1: both + " loaded" + (if nL == 0 then ", no leaves" else if nF == 0 then ", no flowers" else "")
		4: "загружено: " + both + (if nL == 0 then ", листьев нет" else if nF == 0 then ", цветов нет" else "")
		default:
		(
			-- português e espanhol: folha/hoja e flor são femininas, a concordância é a mesma
			local pt = ArtFH_Lang == 2
			local one = if pt then " carregada" else " cargada"
			local many = if pt then " carregadas" else " cargadas"
			local noL = if pt then "nenhuma folha" else "ninguna hoja"
			local noF = if pt then "nenhuma flor" else "ninguna flor"
			if nL > 0 and nF > 0 then (both + many)
			else if nF == 0 then (both + (if nL == 1 then one else many) + ", " + noF)
			else (noL + ", " + both + (if nF == 1 then one else many))
		)
	)
)

-- objetos que o "Pegar seleção" leu (os sliders controlam os materiais deles)
global ArtFH_PickNodes = #()
global ArtFH_TAG = "ArtificeForestHue"
global ArtFH_Dir = getFilenamePath (getSourceFileName())
global ArtFH_Units = #()
global ArtFH_Rollout

-- appData ids
-- no Color Correction: 9100 marca, 9101 "map"/"color", 9102 estado original do "map on"
-- no material:         9110 força original, 9111 porcentagem atual
global ArtFH_ID_TAG = 9100
global ArtFH_ID_KIND = 9101
global ArtFH_ID_ON = 9102
global ArtFH_ID_ORIG = 9110
global ArtFH_ID_PCT = 9111
-- no Color Correction "fonte" criado pelo botão Criar translucência:
-- 9120 marca, 9121 "map" (embrulhou o mapa que já estava no slot) ou "none", 9122 "map on" original,
-- 9123 fração/nível original da translucência
global ArtFH_ID_SRC = 9120
global ArtFH_ID_SRCKIND = 9121
global ArtFH_ID_SRCON = 9122
global ArtFH_ID_SRCFRAC = 9123
global ArtFH_SRC = "ArtificeForestHueSrc"
-- grupos (v1.3): ficam num atributo do material (ArtFH_GroupCA, mais abaixo)
global ArtFH_Groups = #()
global ArtFH_SelGroup = undefined

-- padrões dos ajustes (Gamma em centésimos: 100 = 1.00)
global ArtFH_DefHue = 0
global ArtFH_DefStr = 100
global ArtFH_DefSat = 0
global ArtFH_DefGamma = 100

-- tSlot: o slot da translucência (onde agem Saturação e Gamma)
struct ArtFH_Slot (owner, mapProp, colorProp, onProp)
struct ArtFH_Unit (mat, group, slots, strProp, strKind, strSlot, tSlot)
-- noTransMats: #(material, grupo) de folha/flor sem translucência
struct ArtFH_Stats (nMats = 0, nNamed = 0, nNoTrans = 0, nUnsup = 0, unsupClasses, noTransMats)

-- slot de diffuse: #(mapa, cor, "mapa ligado")
global ArtFH_DiffuseSets = #(
	#(#baseTexmap,     #baseColor,    #baseTexmapOn),       -- CoronaPhysicalMtl
	#(#texmapDiffuse,  #colorDiffuse, #texmapOnDiffuse),    -- CoronaLegacyMtl / CoronaMtl
	#(#texmap_diffuse, #diffuse,      #texmap_diffuse_on),  -- VRayMtl
	#(#base_color_map, #base_color,   #base_color_map_on)   -- Physical Material (só dentro de VRay2Sided)
)

global ArtFH_KnownClasses = #("CoronaPhysicalMtl", "CoronaLegacyMtl", "CoronaMtl", "VRayMtl", "VRay2SidedMtl")

-- propriedades de objetos de scatter que NÃO são as plantas (superfície, áreas, câmera...)
global ArtFH_SkipKeys = #("surf", "area", "spline", "shape", "camera", "excl", "incl", "obstacle", "light", "target")

-- declarações antecipadas (funções que se chamam)
global ArtFH_collectNode
global ArtFH_collectValue
global ArtFH_walk

---------------------------------------------------------------- utilidades

fn ArtFH_get obj p =
(
	if obj == undefined or p == undefined then undefined
	else try (getProperty obj p) catch (undefined)
)

fn ArtFH_has obj p =
(
	(obj != undefined) and (p != undefined) and (try (isProperty obj p) catch (false))
)

fn ArtFH_hasWord s w = (findString s w != undefined)
fn ArtFH_nameGroup txt =
(
	-- minúsculas pelo .NET (o toLower do MAXScript não mexe no cirílico nem em letra acentuada)
	local s = try ((dotNetObject "System.String" (txt as string)).ToLowerInvariant()) catch (toLower (txt as string))
	-- "лист" sozinho também é folha de papel/chapa: só vale como palavra inteira ou nas formas de folhagem
	local ruLeaf = (ArtFH_hasWord s "листь") or (ArtFH_hasWord s "листв") or (ArtFH_hasWord s "листок") or (ArtFH_hasWord s "листоч") or (ArtFH_hasWord s "листик")
	if not ruLeaf do
	(
		local i = findString s "лист"
		while i != undefined and not ruLeaf do
		(
			local nx = if i + 4 <= s.count then s[i + 4] else ""
			if nx == "" or (findString "абвгдеёжзийклмнопрстуфхцчшщъыьэюя" nx) == undefined do ruLeaf = true
			local rest = substring s (i + 4) -1
			local j = findString rest "лист"
			i = if j == undefined then undefined else i + 3 + j
		)
	)
	local isFlower = (ArtFH_hasWord s "petal") or (ArtFH_hasWord s "pétal") or (ArtFH_hasWord s "flower") or (ArtFH_hasWord s "blossom") or \
		((ArtFH_hasWord s "flor") and not (ArtFH_hasWord s "florest") and not (ArtFH_hasWord s "florer")) or \
		(ArtFH_hasWord s "лепест") or (ArtFH_hasWord s "цветок") or (ArtFH_hasWord s "цветк") or (ArtFH_hasWord s "цветы") or (ArtFH_hasWord s "цветоч")
	local isLeaf = (ArtFH_hasWord s "leaf") or (ArtFH_hasWord s "leav") or (ArtFH_hasWord s "folh") or (ArtFH_hasWord s "foliag") or \
		(ArtFH_hasWord s "hoja") or (ArtFH_hasWord s "follaje") or ruLeaf
	if isFlower then #flores else if isLeaf then #folhas else undefined
)

-- guarda um número de forma exata (bit a bit) para o Remover devolver o valor original
fn ArtFH_numToStr v =
(
	if classof v == Integer then ("i:" + (v as string))
	else ("f:" + ((bit.floatAsInt (v as float)) as string))
)

fn ArtFH_strToNum s =
(
	if s == undefined or s.count < 3 then undefined
	else
	(
		local body = substring s 3 -1
		local n = body as integer
		if n == undefined then undefined
		else if s[1] == "i" then n
		else bit.intAsFloat n
	)
)

fn ArtFH_isCC t =
(
	(t != undefined) and (classof t == Color_Correction) and ((getAppData t ArtFH_ID_TAG) == ArtFH_TAG)
)

fn ArtFH_makeSlot m mp cp op =
(
	if (ArtFH_has m mp) and (ArtFH_has m cp) then
		ArtFH_Slot owner:m mapProp:mp colorProp:cp onProp:(if (ArtFH_has m op) then op else undefined)
	else undefined
)

fn ArtFH_diffuseSlot m =
(
	local r = undefined
	if m != undefined do
		for ds in ArtFH_DiffuseSets while r == undefined do
			r = ArtFH_makeSlot m ds[1] ds[2] ds[3]
	r
)

-- nome da classe sem o "_" do começo (no Corona 10+ a classe aparece como "_CoronaPhysicalMtl")
fn ArtFH_className m =
(
	local s = (classof m) as string
	while s.count > 1 and s[1] == "_" do s = substring s 2 -1
	s
)

---------------------------------------------------------------- coleta de materiais da seleção

fn ArtFH_collectValue v mats seenNodes depth =
(
	try
	(
		if isValidNode v then ArtFH_collectNode v mats seenNodes (depth + 1)
		else if (superclassof v) == material then (if (findItem mats v) == 0 do append mats v)
		else if (classof v == Array) or (classof v == ArrayParameter) do
			for x in v do ArtFH_collectValue x mats seenNodes depth
	)
	catch ()
)

fn ArtFH_collectNode n mats seenNodes depth =
(
	if (isValidNode n) and ((findItem seenNodes n) == 0) do
	(
		append seenNodes n
		if n.material != undefined and (findItem mats n.material) == 0 do append mats n.material
		-- scatters (Forest Pack, Chaos Scatter, RailClone...) guardam as plantas em propriedades
		if depth < 3 do
		(
			local props = try (getPropNames n) catch (#())
			for p in props do
			(
				local ps = toLower (p as string)
				local skip = false
				for k in ArtFH_SkipKeys while not skip do
					if (findString ps k) != undefined do skip = true
				if not skip do
					ArtFH_collectValue (ArtFH_get n p) mats seenNodes depth
			)
		)
	)
)

---------------------------------------------------------------- leitura de cada tipo de material

-- devolve um ArtFH_Unit, ou #noTrans, ou #empty
fn ArtFH_analyze m grp =
(
	local cn = ArtFH_className m
	local u = ArtFH_Unit mat:m group:grp slots:#()
	local trans = false

	case cn of
	(
		"CoronaPhysicalMtl":
		(
			local fr = ArtFH_get m #translucencyFraction
			local frMap = ArtFH_get m #translucencyFractionTexmap
			trans = ((isKindOf fr Number) and fr > 0) or (frMap != undefined)
			local d = ArtFH_diffuseSlot m
			if d != undefined do append u.slots d
			local t = ArtFH_makeSlot m #translucencyColorTexmap #translucencyColor #translucencyColorTexmapOn
			if t != undefined do (append u.slots t; u.tSlot = t)
			if isKindOf fr Number do (u.strProp = #translucencyFraction; u.strKind = #frac)
		)
		"CoronaLegacyMtl":
		(
			local lv = ArtFH_get m #levelTranslucency
			local lvMap = ArtFH_get m #texmapTranslucencyFraction
			trans = ((isKindOf lv Number) and lv > 0) or (lvMap != undefined)
			local d = ArtFH_diffuseSlot m
			if d != undefined do append u.slots d
			local t = ArtFH_makeSlot m #texmapTranslucency #colorTranslucency #texmapOnTranslucency
			if t != undefined do (append u.slots t; u.tSlot = t)
			if isKindOf lv Number do (u.strProp = #levelTranslucency; u.strKind = #frac)
		)
		"CoronaMtl":
		(
			local lv = ArtFH_get m #levelTranslucency
			local lvMap = ArtFH_get m #texmapTranslucencyFraction
			trans = ((isKindOf lv Number) and lv > 0) or (lvMap != undefined)
			local d = ArtFH_diffuseSlot m
			if d != undefined do append u.slots d
			local t = ArtFH_makeSlot m #texmapTranslucency #colorTranslucency #texmapOnTranslucency
			if t != undefined do (append u.slots t; u.tSlot = t)
			if isKindOf lv Number do (u.strProp = #levelTranslucency; u.strKind = #frac)
		)
		"VRay2SidedMtl":
		(
			local tc = ArtFH_get m #translucency
			local tm = ArtFH_get m #texmap_translucency
			trans = (tm != undefined) or ((classof tc == Color) and (tc.r + tc.g + tc.b) > 0) or ((isKindOf tc Number) and tc > 0)
			for sp in #(#frontMtl, #backMtl) do
			(
				local sm = ArtFH_get m sp
				if sm != undefined do
				(
					local d = ArtFH_diffuseSlot sm
					if d != undefined do append u.slots d
				)
			)
			if (classof tc == Color) or (tm != undefined) then
			(
				local t = ArtFH_makeSlot m #texmap_translucency #translucency #texmap_translucency_on
				if t != undefined do (append u.slots t; u.strSlot = t; u.tSlot = t; u.strKind = #ccgain)
			)
			else if isKindOf tc Number do (u.strProp = #translucency; u.strKind = #frac)
		)
		"VRayMtl":
		(
			local ton = ArtFH_get m #translucency_on
			trans = (isKindOf ton Number) and ton > 0
			local d = ArtFH_diffuseSlot m
			if d != undefined do append u.slots d
			-- VRayMtl: só hue (a força fica para quem usa VRay2SidedMtl)
		)
	)

	if not trans then #noTrans
	else if u.slots.count == 0 and u.strKind == undefined then #empty
	else u
)

fn ArtFH_walk m inherited slotName visited stats units =
(
	if m != undefined and (findItem visited m) == 0 do
	(
		append visited m
		local cn = ArtFH_className m
		local nSub = try (getNumSubMtls m) catch (0)
		local known = (findItem ArtFH_KnownClasses cn) > 0

		local g = ArtFH_nameGroup m.name
		if g == undefined and slotName != undefined do g = ArtFH_nameGroup slotName
		if g == undefined and cn == "VRay2SidedMtl" do
			for sp in #(#frontMtl, #backMtl) while g == undefined do
			(
				local sm = ArtFH_get m sp
				if sm != undefined do g = ArtFH_nameGroup sm.name
			)
		if g == undefined do g = inherited

		if known then
		(
			stats.nMats += 1
			if g != undefined do
			(
				stats.nNamed += 1
				local r = ArtFH_analyze m g
				if r == #noTrans then
				(
					stats.nNoTrans += 1
					append stats.noTransMats #(m, g)
				)
				else if r == #empty then
				(
					stats.nUnsup += 1
					appendIfUnique stats.unsupClasses cn
				)
				else
				(
					append units r
					-- a frente/verso do VRay2Sided já foram tratados junto
					if cn == "VRay2SidedMtl" do
						for sp in #(#frontMtl, #backMtl) do
						(
							local sm = ArtFH_get m sp
							if sm != undefined do appendIfUnique visited sm
						)
				)
			)
			-- VRay2Sided sem nome de folha: ainda olha frente/verso
			if g == undefined and cn == "VRay2SidedMtl" do
				for i = 1 to nSub do ArtFH_walk (getSubMtl m i) undefined undefined visited stats units
		)
		else if nSub > 0 then
		(
			for i = 1 to nSub do
			(
				local sn = undefined
				if classof m == Multimaterial do sn = try (m.names[i]) catch (undefined)
				ArtFH_walk (getSubMtl m i) g sn visited stats units
			)
		)
		else
		(
			stats.nMats += 1
			if g != undefined do
			(
				stats.nNamed += 1
				stats.nUnsup += 1
				appendIfUnique stats.unsupClasses cn
			)
		)
	)
)

-- varre a seleção. Devolve #nosel ou #(units, stats, nObjetos, nMateriais)
fn ArtFH_scanNodes nodes =
(
	local sel = for n in nodes where isValidNode n collect n
	if sel.count == 0 then #nosel
	else
	(
		local mats = #()
		local seen = #()
		for n in sel do ArtFH_collectNode n mats seen 0
		local stats = ArtFH_Stats unsupClasses:#() noTransMats:#()
		local visited = #()
		local units = #()
		for m in mats do ArtFH_walk m undefined undefined visited stats units
		#(units, stats, sel.count, mats.count)
	)
)

fn ArtFH_scan = ArtFH_scanNodes (selection as array)

---------------------------------------------------------------- aplicar / remover

fn ArtFH_wrapSlot s grp =
(
	local cur = ArtFH_get s.owner s.mapProp
	if ArtFH_isCC cur then cur
	else
	(
		local col = ArtFH_get s.owner s.colorProp
		if cur == undefined and (classof col != Color) then undefined
		else
		(
			local cc = Color_Correction()
			cc.name = "ArtFH_" + (grp as string)
			setAppData cc ArtFH_ID_TAG ArtFH_TAG
			if cur != undefined then
			(
				cc.map = cur
				setAppData cc ArtFH_ID_KIND "map"
			)
			else
			(
				cc.color = col
				setAppData cc ArtFH_ID_KIND "color"
				if s.onProp != undefined do
				(
					setAppData cc ArtFH_ID_ON ((ArtFH_get s.owner s.onProp) as string)
					try (setProperty s.owner s.onProp true) catch ()
				)
			)
			setProperty s.owner s.mapProp cc
			cc
		)
	)
)

fn ArtFH_unwrapSlot s =
(
	local cur = ArtFH_get s.owner s.mapProp
	if ArtFH_isCC cur do
	(
		if (getAppData cur ArtFH_ID_KIND) == "map" then
			setProperty s.owner s.mapProp cur.map
		else
		(
			setProperty s.owner s.mapProp undefined
			local wasOn = getAppData cur ArtFH_ID_ON
			if wasOn != undefined and s.onProp != undefined do
				try (setProperty s.owner s.onProp (wasOn == "true")) catch ()
		)
	)
)

-- onde ficam guardados o valor original e a porcentagem da força:
-- no primeiro Color Correction do Foliant do material (e não no material).
-- Assim o Ctrl+Z do Aplicar/Remover leva junto esses dados (o appData sozinho não entra no undo)
-- e, depois do Remover, não sobra nada velho no material.
fn ArtFH_dataHolder u =
(
	local h = undefined
	for s in u.slots while h == undefined do
	(
		local cc = ArtFH_get s.owner s.mapProp
		if ArtFH_isCC cc do h = cc
	)
	if h == undefined do h = u.mat
	h
)

fn ArtFH_origValue u =
(
	ArtFH_strToNum (getAppData (ArtFH_dataHolder u) ArtFH_ID_ORIG)
)

fn ArtFH_fracValue ov pct =
(
	if pct == 100 then ov
	else if classof ov == Integer then (ov * pct / 100.0)
	else (amin 1.0 (ov * pct / 100.0))
)

fn ArtFH_setStrengthUnit u pct =
(
	local h = ArtFH_dataHolder u
	case u.strKind of
	(
		#frac:
		(
			local o = getAppData h ArtFH_ID_ORIG
			if o == undefined do
			(
				local cur = ArtFH_get u.mat u.strProp
				if isKindOf cur Number do
				(
					o = ArtFH_numToStr cur
					setAppData h ArtFH_ID_ORIG o
				)
			)
			local ov = ArtFH_strToNum o
			if isKindOf ov Number do
				try (setProperty u.mat u.strProp (ArtFH_fracValue ov pct)) catch ()
			setAppData h ArtFH_ID_PCT (pct as string)
		)
		#ccgain:
		(
			local cc = ArtFH_get u.strSlot.owner u.strSlot.mapProp
			if ArtFH_isCC cc do
			(
				cc.lightnessMode = 1
				cc.gainRGB = pct as float
			)
			setAppData h ArtFH_ID_PCT (pct as string)
		)
	)
)

fn ArtFH_setHue grp v =
(
	for u in ArtFH_Units where u.group == grp do
		for s in u.slots do
		(
			local cc = ArtFH_get s.owner s.mapProp
			if ArtFH_isCC cc do cc.hueShift = v as float
		)
)

fn ArtFH_setStrength grp pct =
(
	for u in ArtFH_Units where u.group == grp do ArtFH_setStrengthUnit u pct
)

fn ArtFH_currentHue grp =
(
	local r = 0
	local found = false
	for u in ArtFH_Units where (u.group == grp) and (not found) do
		for s in u.slots while not found do
		(
			local cc = ArtFH_get s.owner s.mapProp
			if ArtFH_isCC cc do (r = cc.hueShift; found = true)
		)
	(r as integer)
)

fn ArtFH_currentStrength grp =
(
	local r = 100
	local found = false
	for u in ArtFH_Units where (u.group == grp) and (u.strKind != undefined) and (not found) do
	(
		local p = getAppData (ArtFH_dataHolder u) ArtFH_ID_PCT
		if p != undefined and (p as integer) != undefined do r = p as integer
		-- o valor real manda: depois de um Ctrl+Z a porcentagem guardada pode estar velha
		case u.strKind of
		(
			#ccgain:
			(
				local cc = ArtFH_get u.strSlot.owner u.strSlot.mapProp
				if ArtFH_isCC cc do r = (cc.gainRGB + 0.5) as integer
			)
			#frac:
			(
				local ov = ArtFH_origValue u
				local cur = ArtFH_get u.mat u.strProp
				if (isKindOf ov Number) and (isKindOf cur Number) and ov > 0 and \
					(abs ((ArtFH_fracValue ov r) - cur)) > 0.0001 do
					r = ((cur * 100.0 / ov) + 0.5) as integer
			)
		)
		found = true
	)
	r
)

---------------------------------------------------------------- saturação e gamma (só na translucência)

-- o Color Correction do Foliant que está no slot da translucência (ou undefined)
fn ArtFH_transCC u =
(
	if u.tSlot == undefined then undefined
	else
	(
		local cc = ArtFH_get u.tSlot.owner u.tSlot.mapProp
		if ArtFH_isCC cc then cc else undefined
	)
)

-- o mapa original do diffuse (o que está dentro do Color Correction de hue do diffuse)
fn ArtFH_diffSource u =
(
	local r = undefined
	for s in u.slots where s != u.tSlot while r == undefined do
	(
		local cur = ArtFH_get s.owner s.mapProp
		if ArtFH_isCC cur then
		(
			if (getAppData cur ArtFH_ID_KIND) == "map" do r = cur.map
		)
		else if cur != undefined do r = cur
	)
	r
)

-- translucência que era só uma cor: enquanto Saturação ou Gamma estiverem fora do padrão,
-- o mapa do diffuse entra no Color Correction da translucência (sem mapa não há o que saturar).
-- Com os dois no padrão, o Color Correction volta a usar a cor original.
fn ArtFH_syncTransLink u =
(
	local cc = ArtFH_transCC u
	if cc != undefined and (getAppData cc ArtFH_ID_KIND) == "color" do
	(
		local need = (abs cc.saturation) > 0.001 or (abs (cc.gammaRGB - 1.0)) > 0.0001
		if need and cc.map == undefined then
		(
			local d = ArtFH_diffSource u
			if d != undefined do cc.map = d
		)
		else if (not need) and cc.map != undefined do cc.map = undefined
	)
)

fn ArtFH_setSat grp v =
(
	for u in ArtFH_Units where u.group == grp do
	(
		local cc = ArtFH_transCC u
		if cc != undefined do
		(
			cc.saturation = v as float
			ArtFH_syncTransLink u
		)
	)
)

-- g em centésimos (100 = 1.00). Usa o modo Advanced (gammaRGB); o gainRGB fica para a Força do VRay2Sided.
fn ArtFH_setGamma grp g =
(
	for u in ArtFH_Units where u.group == grp do
	(
		local cc = ArtFH_transCC u
		if cc != undefined do
		(
			cc.lightnessMode = 1
			cc.gammaRGB = g / 100.0
			ArtFH_syncTransLink u
		)
	)
)

fn ArtFH_currentSat grp =
(
	local r = ArtFH_DefSat
	local found = false
	for u in ArtFH_Units where (u.group == grp) and (not found) do
	(
		local cc = ArtFH_transCC u
		if cc != undefined do (r = (if cc.saturation < 0 then (cc.saturation - 0.5) else (cc.saturation + 0.5)) as integer; found = true)
	)
	r
)

fn ArtFH_currentGamma grp =
(
	local r = ArtFH_DefGamma
	local found = false
	for u in ArtFH_Units where (u.group == grp) and (not found) do
	(
		local cc = ArtFH_transCC u
		if cc != undefined do
		(
			r = if cc.lightnessMode == 1 then ((cc.gammaRGB * 100.0 + 0.5) as integer) else ArtFH_DefGamma
			found = true
		)
	)
	r
)

fn ArtFH_hasTrans grp =
(
	local r = false
	for u in ArtFH_Units where u.group == grp and u.tSlot != undefined while not r do r = true
	r
)

---------------------------------------------------------------- inserção preguiçosa (v1.2.1)

-- algum slot do grupo ainda sem o Color Correction do Foliant?
fn ArtFH_groupNeedsWrap grp =
(
	local r = false
	for u in ArtFH_Units where u.group == grp while not r do
		for s in u.slots while not r do
		(
			local cur = ArtFH_get s.owner s.mapProp
			if not (ArtFH_isCC cur) do
				if cur != undefined or (classof (ArtFH_get s.owner s.colorProp) == Color) do r = true
		)
	r
)

-- algum slot do grupo já com o Color Correction do Foliant?
fn ArtFH_groupHasCC grp =
(
	local r = false
	for u in ArtFH_Units where u.group == grp while not r do
		for s in u.slots while not r do r = ArtFH_isCC (ArtFH_get s.owner s.mapProp)
	r
)

-- põe o Color Correction em todos os materiais do grupo e deixa todos com os mesmos valores
-- (chamar dentro de um undo: assim o primeiro Ctrl+Z desfaz a primeira alteração inteira,
-- inclusive a fração original do Corona, que é gravada aqui antes de mudar)
fn ArtFH_applyGroup grp hue str sat gam =
(
	for u in ArtFH_Units where u.group == grp do for s in u.slots do ArtFH_wrapSlot s grp
	ArtFH_setHue grp hue
	ArtFH_setStrength grp str
	ArtFH_setSat grp sat
	ArtFH_setGamma grp gam
)

---------------------------------------------------------------- grupos por material (v1.3)

-- O grupo é por MATERIAL: o objeto só serve para achar os materiais. Número, nome e objetos de
-- origem ficam num atributo (custom attribute) no próprio material: vai junto com a cena e, ao
-- contrário do appData, entra no Ctrl+Z (pegar, renomear, juntar, mover e remover desfazem certo).
-- A lista é refeita varrendo os materiais da cena; nada fica guardado fora deles.
global ArtFH_GroupCA = attributes "ArtificeForestHueGroup" version:1 attribID:#(0x46e1a3b7, 0x1c5f9d28)
(
	parameters main
	(
		gid type:#integer default:0
		gname type:#string default:""
		gsrc type:#string default:""
	)
)

fn ArtFH_matCA m = (try (custAttributes.get m ArtFH_GroupCA) catch (undefined))

-- grupo do material (inteiro) ou undefined
fn ArtFH_matGroup m =
(
	local ca = ArtFH_matCA m
	if ca == undefined or ca.gid <= 0 then undefined else ca.gid
)

-- materiais de folha/flor (com translucência ou VRayMtl) dos objetos dados
fn ArtFH_unitsOf nodes =
(
	local mats = #()
	local seen = #()
	for n in nodes where isValidNode n do ArtFH_collectNode n mats seen 0
	local stats = ArtFH_Stats unsupClasses:#() noTransMats:#()
	local visited = #()
	local units = #()
	for m in mats do ArtFH_walk m undefined undefined visited stats units
	units
)

-- todos os da cena (objetos, Forest, scatters, Multi/Sub e sceneMaterials)
fn ArtFH_sceneUnits =
(
	local mats = #()
	local seen = #()
	for n in objects do ArtFH_collectNode n mats seen 0
	-- a lista de materiais da cena só é atualizada quando pedida (sem isso, material de objeto
	-- apagado continuaria aparecendo como grupo)
	try (updateSceneMaterialLib()) catch ()
	for m in sceneMaterials do appendIfUnique mats m
	local stats = ArtFH_Stats unsupClasses:#() noTransMats:#()
	local visited = #()
	local units = #()
	for m in mats do ArtFH_walk m undefined undefined visited stats units
	units
)

struct ArtFH_Group (id, name, units, sources)

-- refaz a lista de grupos (ordenada pelo número)
fn ArtFH_buildGroups =
(
	local byId = #()
	local groups = #()
	for u in ArtFH_sceneUnits() do
	(
		local ca = ArtFH_matCA u.mat
		if ca != undefined and ca.gid > 0 do
		(
			local k = findItem byId ca.gid
			if k == 0 do
			(
				append byId ca.gid
				append groups (ArtFH_Group id:ca.gid name:(if ca.gname == "" then (ArtFH_F "Grupo {1}" #(ca.gid)) else ca.gname) units:#() sources:#())
				k = byId.count
			)
			append groups[k].units u
			for nm in (filterString ca.gsrc "|") do appendIfUnique groups[k].sources nm
		)
	)
	fn byNum a b = a.id - b.id
	qsort groups byNum
	ArtFH_Groups = groups
	groups
)

fn ArtFH_findGroup id =
(
	local r = undefined
	for g in ArtFH_Groups while r == undefined do if g.id == id do r = g
	r
)

fn ArtFH_nextGroupId =
(
	local mx = 0
	for g in ArtFH_Groups do mx = amax mx g.id
	mx + 1
)

-- nome livre: "Forest_Arbustos", "Forest_Arbustos 2", ...
fn ArtFH_uniqueName base exceptId:undefined =
(
	if base == "" do base = "Grupo"
	local taken = for g in ArtFH_Groups where g.id != exceptId collect (toLower g.name)
	local nm = base
	local i = 2
	while (findItem taken (toLower nm)) > 0 do (nm = base + " " + (i as string); i += 1)
	nm
)

fn ArtFH_joinNames arr =
(
	local txt = ""
	for nm in arr do txt += (if txt == "" then "" else "|") + nm
	txt
)

-- põe os materiais no grupo (chamar dentro de um undo)
fn ArtFH_tagGroup units id nm sources =
(
	local txt = ArtFH_joinNames sources
	for u in units do
	(
		local ca = ArtFH_matCA u.mat
		if ca == undefined do
		(
			custAttributes.add u.mat ArtFH_GroupCA
			ca = ArtFH_matCA u.mat
		)
		if ca != undefined do
		(
			ca.gid = id
			ca.gname = nm
			ca.gsrc = txt
		)
	)
)

-- tira o atributo dos materiais (chamar dentro de um undo)
fn ArtFH_untagGroup units =
(
	for u in units where (ArtFH_matCA u.mat) != undefined do
		try (custAttributes.delete u.mat ArtFH_GroupCA) catch ()
)

fn ArtFH_renameGroup g nm =
(
	for u in g.units do (local ca = ArtFH_matCA u.mat; if ca != undefined do ca.gname = nm)
	g.name = nm
)

-- objetos visíveis da cena que usam algum desses materiais (exceto os de "except").
-- Os objetos de biblioteca escondidos do Forest Pack ficam de fora.
fn ArtFH_nodesUsing mats except:#() =
(
	local r = #()
	for n in objects where (not n.isHiddenInVpt) and (findItem except n) == 0 do
	(
		local has = false
		for u in (ArtFH_unitsOf #(n)) while not has do if (findItem mats u.mat) > 0 do has = true
		if has do append r n
	)
	r
)

-- valores atuais do grupo de destino, por parte: #(hue, força, sat, gamma) de folhas e de flores
fn ArtFH_groupValues units =
(
	local keep = ArtFH_Units
	ArtFH_Units = units
	local v = #( \
		#(ArtFH_currentHue #folhas, ArtFH_currentStrength #folhas, ArtFH_currentSat #folhas, ArtFH_currentGamma #folhas), \
		#(ArtFH_currentHue #flores, ArtFH_currentStrength #flores, ArtFH_currentSat #flores, ArtFH_currentGamma #flores))
	ArtFH_Units = keep
	v
)

-- os materiais "moved" passam a ter os valores do grupo de destino (chamar dentro de um undo).
-- Parte (folhas/flores) que não tem Color Correction em nenhum dos dois já está igual: fica como está.
fn ArtFH_adoptValues destUnits moved =
(
	local v = ArtFH_groupValues destUnits
	local keep = ArtFH_Units
	ArtFH_Units = moved
	for i = 1 to 2 do
	(
		local grp = if i == 1 then #folhas else #flores
		local destHasCC = false
		ArtFH_Units = destUnits
		destHasCC = ArtFH_groupHasCC grp
		ArtFH_Units = moved
		if destHasCC or (ArtFH_groupHasCC grp) do ArtFH_applyGroup grp v[i][1] v[i][2] v[i][3] v[i][4]
	)
	ArtFH_Units = keep
)

-- move os materiais para o grupo dest e eles herdam os valores dele (chamar dentro de um undo)
fn ArtFH_moveToGroup units dest extraSources:#() =
(
	local destUnits = for u in dest.units where (for x in units where x.mat == u.mat collect x).count == 0 collect u
	local srcs = deepCopy dest.sources
	for nm in extraSources do appendIfUnique srcs nm
	-- o nome dos objetos de origem vale para o grupo inteiro
	ArtFH_tagGroup (destUnits + units) dest.id dest.name srcs
	ArtFH_adoptValues destUnits units
)

---------------------------------------------------------------- criar translucência a partir do diffuse

-- propriedades por tipo: #(fração/nível ou undefined, mapa, "mapa ligado", material de onde vem o diffuse)
fn ArtFH_createProps m =
(
	case (ArtFH_className m) of
	(
		"CoronaPhysicalMtl": #(#translucencyFraction, #translucencyColorTexmap, #translucencyColorTexmapOn, m)
		"CoronaLegacyMtl": #(#levelTranslucency, #texmapTranslucency, #texmapOnTranslucency, m)
		"CoronaMtl": #(#levelTranslucency, #texmapTranslucency, #texmapOnTranslucency, m)
		"VRay2SidedMtl": #(undefined, #texmap_translucency, #texmap_translucency_on, (ArtFH_get m #frontMtl))
		default: undefined
	)
)

fn ArtFH_canCreate m = (ArtFH_createProps m) != undefined

fn ArtFH_isSrc t =
(
	(t != undefined) and (classof t == Color_Correction) and ((getAppData t ArtFH_ID_SRC) == ArtFH_SRC)
)

-- liga a translucência usando o diffuse. Tudo o que é preciso para desfazer fica no Color Correction
-- "fonte" que vai para o slot (assim o Ctrl+Z leva junto). Devolve true se mudou o material.
fn ArtFH_createTrans m =
(
	local p = ArtFH_createProps m
	if p == undefined then false
	else
	(
		local cur = ArtFH_get m p[2]
		if ArtFH_isSrc cur then false
		else
		(
			local src = Color_Correction()
			src.name = "ArtFH_translucencia"
			setAppData src ArtFH_ID_SRC ArtFH_SRC
			if cur != undefined then
			(
				-- já havia um mapa no slot (só a fração estava em zero): usa esse mapa
				src.map = cur
				setAppData src ArtFH_ID_SRCKIND "map"
			)
			else
			(
				setAppData src ArtFH_ID_SRCKIND "none"
				local d = ArtFH_diffuseSlot p[4]
				local dm = if d != undefined then (ArtFH_get d.owner d.mapProp) else undefined
				if dm != undefined then src.map = dm
				else if d != undefined do
				(
					local dc = ArtFH_get d.owner d.colorProp
					if classof dc == Color do src.color = dc
				)
			)
			setAppData src ArtFH_ID_SRCON ((ArtFH_get m p[3]) as string)
			if p[1] != undefined then
			(
				local fr = ArtFH_get m p[1]
				if isKindOf fr Number do setAppData src ArtFH_ID_SRCFRAC (ArtFH_numToStr fr)
			)
			else
			(
				-- VRay2Sided: a translucência é o próprio mapa; metade do diffuse é um começo comum
				src.lightnessMode = 1
				src.gainRGB = 50.0
			)
			setProperty m p[2] src
			try (setProperty m p[3] true) catch ()
			if p[1] != undefined do try (setProperty m p[1] 0.5) catch ()
			true
		)
	)
)

-- desfaz o Criar translucência (se o slot tem o Color Correction fonte)
fn ArtFH_restoreSrc m =
(
	local p = ArtFH_createProps m
	if p != undefined do
	(
		local cur = ArtFH_get m p[2]
		if ArtFH_isSrc cur do
		(
			local fr = ArtFH_strToNum (getAppData cur ArtFH_ID_SRCFRAC)
			local wasOn = getAppData cur ArtFH_ID_SRCON
			setProperty m p[2] (if (getAppData cur ArtFH_ID_SRCKIND) == "map" then cur.map else undefined)
			if wasOn != undefined do try (setProperty m p[3] (wasOn == "true")) catch ()
			if p[1] != undefined and (isKindOf fr Number) do try (setProperty m p[1] fr) catch ()
		)
	)
)

fn ArtFH_removeUnits units =
(
	for u in units do
	(
		-- lê o original antes de tirar o Color Correction (é nele que fica guardado)
		local ov = if u.strKind == #frac then ArtFH_origValue u else undefined
		for s in u.slots do ArtFH_unwrapSlot s
		if isKindOf ov Number do try (setProperty u.mat u.strProp ov) catch ()
		try (deleteAppData u.mat ArtFH_ID_ORIG) catch ()
		try (deleteAppData u.mat ArtFH_ID_PCT) catch ()
		-- e, se a translucência foi criada pelo Foliant, volta ao que era antes
		ArtFH_restoreSrc u.mat
	)
)

fn ArtFH_countGroup units grp =
(
	local n = 0
	for u in units where u.group == grp do n += 1
	n
)

fn ArtFH_reasons r =
(
	local stats = r[2]
	local s = (ArtFH_T "Nenhum material translúcido de folha ou flor foi encontrado na seleção.") + "\n\n"
	s += (ArtFH_T "O que o Foliant viu:") + "\n"
	if r[4] == 0 then
		s += (ArtFH_T "• Os objetos selecionados não têm material aplicado.") + "\n"
	else
		s += (ArtFH_F "• {1} em {2}." #(ArtFH_N stats.nMats "material", ArtFH_N r[3] "objetos selecionados (em)", stats.nMats, r[3])) + "\n"
	if r[4] > 0 and stats.nNamed == 0 do
		s += (ArtFH_T "• Nenhum material tem leaf, folha, hoja, лист ou petal no nome. Renomeie o material da folha (ex.: Carvalho_Leaf) e tente de novo.") + "\n"
	if stats.nNoTrans > 0 do
	(
		local nC = 0
		for x in stats.noTransMats where ArtFH_canCreate x[1] do nC += 1
		s += (ArtFH_F "• {1}:" #(ArtFH_N stats.nNoTrans "sem translucência")) + "\n"
		for i = 1 to (amin 8 stats.noTransMats.count) do s += "    " + stats.noTransMats[i][1].name + "\n"
		if stats.noTransMats.count > 8 do s += "    ...\n"
		if nC > 0 do s += (ArtFH_T "  Para ligar a translucência usando o diffuse, clique em \"Criar translucência a partir do diffuse\" na janela do Foliant.") + "\n"
		if nC < stats.nNoTrans do s += (ArtFH_T "  VRayMtl: o Foliant não cria a translucência nele; use o VRay2SidedMtl.") + "\n"
	)
	if stats.nUnsup > 0 do
	(
		local cls = ""
		for c in stats.unsupClasses do cls += (if cls == "" then "" else ", ") + c
		s += (ArtFH_F "• {1}: tipo que esta versão não lê ({2}). Ela lê Corona Physical, Corona Legacy, VRayMtl e VRay2SidedMtl." #(ArtFH_N stats.nUnsup "material de folha/flor", cls)) + "\n"
	)
	s += "\n" + (ArtFH_T "Dica: em Forest Pack, Chaos Scatter ou RailClone, selecione o próprio scatter, não a superfície.")
	s
)

---------------------------------------------------------------- estilo (o mesmo do AeroCam)

-- cores e fontes copiadas do AeroCam, para as janelas da Artifice terem a mesma cara.
-- fundo 12,14,19 · campos 20,22,27 · borda 42,47,58 · azul 1,63,182 · azul claro 126,156,255
fn ArtFH_rgb r g b = ((dotNetClass "System.Drawing.Color").FromArgb r g b)

fn ArtFH_font size bold =
(
	local fs = dotNetClass "System.Drawing.FontStyle"
	dotNetObject "System.Drawing.Font" "Segoe UI" (size as float) (if bold then fs.Bold else fs.Regular)
)

-- lê a imagem para a memória (não trava o arquivo). O PictureBox respeita a transparência do PNG.
fn ArtFH_loadImage fname =
(
	local f = ArtFH_Dir + fname
	if not (doesFileExist f) then undefined
	else try
	(
		local bytes = (dotNetClass "System.IO.File").ReadAllBytes f
		local ms = dotNetObject "System.IO.MemoryStream" bytes
		(dotNetClass "System.Drawing.Image").FromStream ms
	)
	catch (undefined)
)

fn ArtFH_setImage pb fname =
(
	try
	(
		local old = pb.Image
		pb.Image = undefined
		if old != undefined do old.Dispose()
		if fname != "" do pb.Image = ArtFH_loadImage fname
	)
	catch ()
)

-- botão chapado; kind: 1 = principal (azul), 2 = secundário (tinta)
fn ArtFH_styleBtn b txt kind fontSize =
(
	try
	(
		b.Text = txt
		try (b.UseMnemonic = false) catch ()  -- v1.3.1: o "&" de um nome não vira atalho de teclado (e não some)
		b.FlatStyle = (dotNetClass "System.Windows.Forms.FlatStyle").Flat
		b.Cursor = (dotNetClass "System.Windows.Forms.Cursors").Hand
		b.Font = ArtFH_font fontSize true
		b.TabStop = false
		if kind == 1 then
		(
			b.BackColor = ArtFH_rgb 1 63 182
			b.ForeColor = ArtFH_rgb 255 255 255
			b.FlatAppearance.BorderSize = 0
			b.FlatAppearance.MouseOverBackColor = ArtFH_rgb 10 79 209
			b.FlatAppearance.MouseDownBackColor = ArtFH_rgb 0 44 128
		)
		else
		(
			b.BackColor = ArtFH_rgb 20 22 27
			b.ForeColor = ArtFH_rgb 185 189 198
			b.FlatAppearance.BorderSize = 1
			b.FlatAppearance.BorderColor = ArtFH_rgb 42 47 58
			b.FlatAppearance.MouseOverBackColor = ArtFH_rgb 30 34 43
			b.FlatAppearance.MouseDownBackColor = ArtFH_rgb 42 47 58
		)
	)
	catch (format "Foliant: não deu para estilizar um botão (%).\n" (getCurrentException()))
)

-- kind: 1 = rótulo, 2 = dica, 3 = título de seção
fn ArtFH_initLabel lb txt kind =
(
	try
	(
		lb.AutoSize = false
		lb.UseMnemonic = false  -- v1.3.1: "Grass & spikes" não vira "Grass  spikes"
		lb.Text = txt
		lb.BackColor = ArtFH_rgb 12 14 19
		lb.TextAlign = (dotNetClass "System.Drawing.ContentAlignment").MiddleLeft
		case kind of
		(
			1: (lb.ForeColor = ArtFH_rgb 217 219 224; lb.Font = ArtFH_font 9 false)
			2: (lb.ForeColor = ArtFH_rgb 155 160 170; lb.Font = ArtFH_font 8.5 false)
			default: (lb.ForeColor = ArtFH_rgb 126 156 255; lb.Font = ArtFH_font 8 true)
		)
	)
	catch ()
)

-- campo numérico; desligado fica só leitura e apagado (como o AeroCam faz)
fn ArtFH_setRO tb ro =
(
	try
	(
		tb.ReadOnly = ro
		tb.BackColor = ArtFH_rgb 20 22 27
		tb.ForeColor = if ro then (ArtFH_rgb 91 96 107) else (ArtFH_rgb 242 241 236)
		tb.Cursor = if ro then (dotNetClass "System.Windows.Forms.Cursors").Default else (dotNetClass "System.Windows.Forms.Cursors").IBeam
	)
	catch ()
)

fn ArtFH_initNum tb =
(
	try
	(
		tb.BorderStyle = (dotNetClass "System.Windows.Forms.BorderStyle").FixedSingle
		tb.TextAlign = (dotNetClass "System.Windows.Forms.HorizontalAlignment").Right
		tb.Font = ArtFH_font 9 false
		ArtFH_setRO tb false
	)
	catch ()
)

fn ArtFH_parseNum txt =
(
	local v = undefined
	try (v = (substituteString (trimLeft (trimRight txt " %°")) "," ".") as float) catch ()
	v
)

-- manda o painel de fundo para trás de todos os outros controles (ordem das janelas do Windows).
-- O Max põe cada dotNetControl numa janela própria; sem isso o painel ficaria por cima e pegaria os cliques.
global ArtFH_W32
fn ArtFH_sendToBack ctl =
(
	try
	(
		if ArtFH_W32 == undefined do
		(
			local src = "using System; using System.Runtime.InteropServices;\n" + \
				"public class ArtFHWin32 {\n" + \
				"  [DllImport(\"user32.dll\")] static extern bool SetWindowPos(IntPtr h, IntPtr after, int x, int y, int cx, int cy, uint flags);\n" + \
				"  [DllImport(\"user32.dll\")] static extern IntPtr GetParent(IntPtr h);\n" + \
				"  [DllImport(\"user32.dll\")] static extern int GetWindowLong(IntPtr h, int i);\n" + \
				"  [DllImport(\"user32.dll\")] static extern int SetWindowLong(IntPtr h, int i, int v);\n" + \
				"  public static bool ToBack(long child) {\n" + \
				"    IntPtr host = GetParent(new IntPtr(child));\n" + \
				"    if (host == IntPtr.Zero) return false;\n" + \
				"    SetWindowLong(host, -16, GetWindowLong(host, -16) | 0x04000000);\n" + \
				"    return SetWindowPos(host, new IntPtr(1), 0, 0, 0, 0, 0x0013);\n" + \
				"  }\n}\n"
			local prov = dotNetObject "Microsoft.CSharp.CSharpCodeProvider"
			local pars = dotNetObject "System.CodeDom.Compiler.CompilerParameters"
			pars.GenerateInMemory = true
			pars.ReferencedAssemblies.Add "System.dll"
			local res = prov.CompileAssemblyFromSource pars #(src)
			if res.Errors.Count == 0 do ArtFH_W32 = res.CompiledAssembly.CreateInstance "ArtFHWin32"
		)
		if ArtFH_W32 != undefined then ArtFH_W32.ToBack ctl.Handle else false
	)
	catch (format "Foliant: não deu para pôr o fundo atrás (%).\n" (getCurrentException()); false)
)

-- menu de clique direito escuro (as cores do AeroCam). O WinForms não deixa trocar as cores do
-- destaque sem uma classe; ela é compilada uma vez por sessão do Max.
global ArtFH_MenuAsm
fn ArtFH_darkRenderer =
(
	try
	(
		if ArtFH_MenuAsm == undefined do
		(
			local src = "using System; using System.Drawing; using System.Windows.Forms;\n" + \
				"public class ArtFHDarkColors : ProfessionalColorTable {\n" + \
				"  static Color C(int r, int g, int b) { return Color.FromArgb(r, g, b); }\n" + \
				"  public override Color ToolStripDropDownBackground { get { return C(20,22,27); } }\n" + \
				"  public override Color ImageMarginGradientBegin { get { return C(20,22,27); } }\n" + \
				"  public override Color ImageMarginGradientMiddle { get { return C(20,22,27); } }\n" + \
				"  public override Color ImageMarginGradientEnd { get { return C(20,22,27); } }\n" + \
				"  public override Color MenuBorder { get { return C(42,47,58); } }\n" + \
				"  public override Color MenuItemBorder { get { return C(1,63,182); } }\n" + \
				"  public override Color MenuItemSelected { get { return C(1,63,182); } }\n" + \
				"  public override Color MenuItemSelectedGradientBegin { get { return C(1,63,182); } }\n" + \
				"  public override Color MenuItemSelectedGradientEnd { get { return C(1,63,182); } }\n" + \
				"  public override Color MenuItemPressedGradientBegin { get { return C(0,44,128); } }\n" + \
				"  public override Color MenuItemPressedGradientEnd { get { return C(0,44,128); } }\n" + \
				"  public override Color SeparatorDark { get { return C(42,47,58); } }\n" + \
				"  public override Color SeparatorLight { get { return C(20,22,27); } }\n" + \
				"}\n" + \
				"public class ArtFHDarkMenuRenderer : ToolStripProfessionalRenderer {\n" + \
				"  public ArtFHDarkMenuRenderer() : base(new ArtFHDarkColors()) { RoundedEdges = false; }\n" + \
				"  protected override void OnRenderArrow(ToolStripArrowRenderEventArgs e) { e.ArrowColor = Color.FromArgb(217,219,224); base.OnRenderArrow(e); }\n" + \
				"  protected override void OnRenderItemText(ToolStripItemTextRenderEventArgs e) { e.TextColor = e.Item.Enabled ? Color.FromArgb(217,219,224) : Color.FromArgb(91,96,107); base.OnRenderItemText(e); }\n" + \
				"}\n"
			local prov = dotNetObject "Microsoft.CSharp.CSharpCodeProvider"
			local pars = dotNetObject "System.CodeDom.Compiler.CompilerParameters"
			pars.GenerateInMemory = true
			pars.ReferencedAssemblies.Add "System.dll"
			pars.ReferencedAssemblies.Add "System.Drawing.dll"
			pars.ReferencedAssemblies.Add "System.Windows.Forms.dll"
			local res = prov.CompileAssemblyFromSource pars #(src)
			if res.Errors.Count == 0 then ArtFH_MenuAsm = res.CompiledAssembly
			else format "Foliant: menu escuro não compilou (%).\n" (res.Errors.Item[0].ErrorText)
		)
		if ArtFH_MenuAsm != undefined then ArtFH_MenuAsm.CreateInstance "ArtFHDarkMenuRenderer" else undefined
	)
	catch (undefined)
)

-- clique num item do menu do grupo (o Tag diz qual ação)
fn ArtFH_menuClick s e = (try (ArtFH_Rollout.menuAction (s.Tag as string)) catch (format "Foliant: %\n" (getCurrentException())))

---------------------------------------------------------------- janela

try (destroyDialog ArtFH_Rollout) catch ()

-- sliders: 1..4 = Folhas (hue, força, saturação, gamma), 5..8 = Flores (na mesma ordem)
rollout ArtFH_Rollout "Foliant"
(
	local vals = #(0, 100, 0, 100, 0, 100, 0, 100)
	local mins = #(-180, 0, -100, 50, -180, 0, -100, 50)
	local maxs = #(180, 200, 100, 200, 180, 200, 100, 200)
	local defs = #(0, 100, 0, 100, 0, 100, 0, 100)
	local ens = #(false, false, false, false, false, false, false, false)
	local drag = 0
	-- a próxima mudança ao vivo abre um registro de undo (começo de um gesto)
	local recNext = true
	-- lista de grupos: evita reagir à própria troca de seleção; grupo sendo renomeado; menu aberto
	local listBusy = false
	local renameId = undefined
	local curMenu = undefined
	local busy = true
	local focusTb = 0
	local sliders = #()
	local fields = #()
	local labels = #()
	-- folhas/flores sem translucência que o botão pode consertar: #(material, grupo)
	local pending = #()
	-- controles que descem quando o botão Criar translucência aparece
	local movers = #()
	local moverY = #()
	local baseH = 886
	-- faixa "Conheça outros plugins": mouse em cima e imagem da logo
	local promoHover = false
	local promoLogo = undefined
	local ttMain = undefined
	local updTicks = 0
	local updManual = false
	local createOff = 30
	local cBg, cTrack, cFill, cFillOff, cKnob, cKnobOff, cTick

	-- fundo da janela inteira. No 3ds Max o bgcolor do createDialog é um pincel só, global, para todas as
	-- janelas MAXScript com controles .NET: abrir ou fechar outra janela (o AeroCam, por exemplo) muda o fundo
	-- desta para cinza ou branco. Este painel cobre tudo e garante o fundo escuro. Ele tem que ser o primeiro
	-- controle declarado, e ao abrir ArtFH_sendToBack o põe atrás dos outros.
	dotNetControl pnlBg "System.Windows.Forms.Panel" pos:[0, 0] width:360 height:960
	dotNetControl pbHdr "System.Windows.Forms.PictureBox" pos:[0, 0] width:360 height:64
	dotNetControl btnApply "System.Windows.Forms.Button" pos:[8, 74] width:344 height:40
	dotNetControl lbStatus "System.Windows.Forms.Label" pos:[12, 120] width:340 height:34
	-- caixa para renomear o grupo no lugar (fica fora da janela quando não está em uso)
	dotNetControl tbRename "System.Windows.Forms.TextBox" pos:[-400, -400] width:200 height:22
	dotNetControl lbEmpty "System.Windows.Forms.Label" pos:[8, 158] width:344 height:104
	dotNetControl lstG "System.Windows.Forms.ListBox" pos:[8, 158] width:344 height:104
	dotNetControl btnCreate "System.Windows.Forms.Button" pos:[8, 266] width:344 height:24

	dotNetControl hdL "System.Windows.Forms.Label" pos:[12, 270] width:340 height:20
	dotNetControl lb1 "System.Windows.Forms.Label" pos:[12, 292] width:240 height:22
	dotNetControl tb1 "System.Windows.Forms.TextBox" pos:[262, 292] width:90 height:22
	dotNetControl sl1 "System.Windows.Forms.PictureBox" pos:[8, 316] width:344 height:22
	dotNetControl lb2 "System.Windows.Forms.Label" pos:[12, 340] width:240 height:22
	dotNetControl tb2 "System.Windows.Forms.TextBox" pos:[262, 340] width:90 height:22
	dotNetControl sl2 "System.Windows.Forms.PictureBox" pos:[8, 364] width:344 height:22
	dotNetControl lb3 "System.Windows.Forms.Label" pos:[12, 388] width:240 height:22
	dotNetControl tb3 "System.Windows.Forms.TextBox" pos:[262, 388] width:90 height:22
	dotNetControl sl3 "System.Windows.Forms.PictureBox" pos:[8, 412] width:344 height:22
	dotNetControl lb4 "System.Windows.Forms.Label" pos:[12, 436] width:240 height:22
	dotNetControl tb4 "System.Windows.Forms.TextBox" pos:[262, 436] width:90 height:22
	dotNetControl sl4 "System.Windows.Forms.PictureBox" pos:[8, 460] width:344 height:22
	dotNetControl hdF "System.Windows.Forms.Label" pos:[12, 496] width:340 height:20
	dotNetControl lb5 "System.Windows.Forms.Label" pos:[12, 518] width:240 height:22
	dotNetControl tb5 "System.Windows.Forms.TextBox" pos:[262, 518] width:90 height:22
	dotNetControl sl5 "System.Windows.Forms.PictureBox" pos:[8, 542] width:344 height:22
	dotNetControl lb6 "System.Windows.Forms.Label" pos:[12, 566] width:240 height:22
	dotNetControl tb6 "System.Windows.Forms.TextBox" pos:[262, 566] width:90 height:22
	dotNetControl sl6 "System.Windows.Forms.PictureBox" pos:[8, 590] width:344 height:22
	dotNetControl lb7 "System.Windows.Forms.Label" pos:[12, 614] width:240 height:22
	dotNetControl tb7 "System.Windows.Forms.TextBox" pos:[262, 614] width:90 height:22
	dotNetControl sl7 "System.Windows.Forms.PictureBox" pos:[8, 638] width:344 height:22
	dotNetControl lb8 "System.Windows.Forms.Label" pos:[12, 662] width:240 height:22
	dotNetControl tb8 "System.Windows.Forms.TextBox" pos:[262, 662] width:90 height:22
	dotNetControl sl8 "System.Windows.Forms.PictureBox" pos:[8, 686] width:344 height:22
	dotNetControl btnReset "System.Windows.Forms.Button" pos:[8, 720] width:170 height:24
	dotNetControl btnRemove "System.Windows.Forms.Button" pos:[182, 720] width:170 height:24

	-- chamariz: faixa azul grande que abre a página dos plugins da Artifice
	dotNetControl pbPromo "System.Windows.Forms.PictureBox" pos:[8, 756] width:344 height:76
	dotNetControl lnFoot "System.Windows.Forms.Label" pos:[8, 844] width:344 height:1
	dotNetControl lbVer "System.Windows.Forms.Label" pos:[12, 852] width:244 height:22
	-- procurar atualização (o aviso de versão nova aparece no próprio rodapé)
	dotNetControl btnUpd "System.Windows.Forms.Button" pos:[262, 851] width:24 height:24
	timer updTimer interval:250 active:false
	-- idioma: mesmo botão do AeroCam (62x24, x 290, mostra o idioma atual e troca a cada clique)
	dotNetControl btnLang "System.Windows.Forms.Button" pos:[290, 851] width:62 height:24

	---------------------------------------------------------- status

	-- kind: #hint (cinza), #result (azul claro), #warn (âmbar)
	fn setStatus txt kind =
	(
		try
		(
			lbStatus.Text = txt
			lbStatus.ForeColor = case kind of
			(
				#result: ArtFH_rgb 126 156 255
				#warn: ArtFH_rgb 255 196 92
				default: ArtFH_rgb 155 160 170
			)
			lbStatus.Refresh()
		)
		catch ()
	)

	---------------------------------------------------------- sliders desenhados (mesmas cores do AeroCam)

	-- 1 hue, 2 força, 3 saturação, 4 gamma
	fn kindOf idx = ((mod (idx - 1) 4) as integer) + 1
	fn grpOf idx = if idx <= 4 then #folhas else #flores

	-- margem para a bolinha não sair da área
	fn sPad = 9

	fn valToX idx w =
	(
		local t = (vals[idx] - mins[idx]) as float / (maxs[idx] - mins[idx])
		(sPad()) + t * (w - 2 * (sPad()))
	)

	fn roundInt v = (if v < 0 then (v - 0.5) else (v + 0.5)) as integer

	fn xToVal idx x w =
	(
		local t = (x - (sPad())) as float / (w - 2 * (sPad()))
		t = amax 0.0 (amin 1.0 t)
		roundInt (mins[idx] + t * (maxs[idx] - mins[idx]))
	)

	fn paintSlider idx e =
	(
		try
		(
			local ctl = sliders[idx]
			local g = e.Graphics
			g.SmoothingMode = (dotNetClass "System.Drawing.Drawing2D.SmoothingMode").AntiAlias
			local w = ctl.Width as float
			local cy = (ctl.Height as float) / 2.0
			local x0 = (sPad()) as float
			local x1 = w - x0
			local en = ens[idx]
			-- trilho
			local br = dotNetObject "System.Drawing.SolidBrush" cTrack
			g.FillRectangle br x0 (cy - 2.0) (x1 - x0) 4.0
			-- marca do valor padrão
			local rx = x0 + ((defs[idx] - mins[idx]) as float / (maxs[idx] - mins[idx])) * (x1 - x0)
			br.Color = cTick
			g.FillRectangle br (rx - 1.0) (cy - 6.0) 2.0 12.0
			-- trecho entre o padrão e o valor atual
			local kx = valToX idx w
			br.Color = if en then cFill else cFillOff
			g.FillRectangle br (amin rx kx) (cy - 2.0) (abs (kx - rx)) 4.0
			-- bolinha
			br.Color = if en then cKnob else cKnobOff
			g.FillEllipse br (kx - 7.0) (cy - 7.0) 14.0 14.0
			br.Dispose()
		)
		catch ()
	)

	-- Gamma é guardado em centésimos e mostrado como 1.00
	fn fmtVal idx =
	(
		if (kindOf idx) == 4 then formattedPrint (vals[idx] / 100.0) format:".2f"
		else (vals[idx] as string)
	)

	fn parseField idx =
	(
		local v = ArtFH_parseNum fields[idx].Text
		if v != undefined and (kindOf idx) == 4 do v = v * 100.0
		v
	)

	-- mostra o valor no campo e no slider, sem mexer nos materiais
	fn showVal idx =
	(
		local was = busy
		busy = true
		try
		(
			fields[idx].Text = fmtVal idx
			sliders[idx].Invalidate()
		)
		catch ()
		busy = was
	)

	fn setOne idx =
	(
		local grp = grpOf idx
		case (kindOf idx) of
		(
			1: ArtFH_setHue grp vals[idx]
			2: ArtFH_setStrength grp vals[idx]
			3: ArtFH_setSat grp vals[idx]
			4: ArtFH_setGamma grp vals[idx]
		)
	)

	-- primeira mudança do grupo: põe os Color Corrections num registro de undo "Foliant"
	-- (o Pegar seleção não muda nada). Depois disso as mudanças ao vivo ficam fora do undo.
	fn liveSet idx =
	(
		local grp = grpOf idx
		local first = if grp == #folhas then 1 else 5
		if ArtFH_groupNeedsWrap grp then
			undo "Foliant" on (ArtFH_applyGroup grp vals[first] vals[first + 1] vals[first + 2] vals[first + 3])
		else
		(
			-- cada gesto (arrastar, digitar num campo, seta) vira um registro de undo: só a primeira
			-- mudança entra; o Ctrl+Z volta ao valor de antes do gesto
			if recNext then undo "Foliant" on (setOne idx)
			else undo off (setOne idx)
		)
		recNext = false
	)

	-- muda o valor e aplica ao vivo nos materiais
	fn applyVal idx v =
	(
		if ens[idx] do
		(
			v = amax mins[idx] (amin maxs[idx] (v as integer))
			if v != vals[idx] then
			(
				vals[idx] = v
				showVal idx
				sliders[idx].Update()
				liveSet idx
			)
			else showVal idx
		)
	)

	fn commitField idx =
	(
		local v = parseField idx
		if v == undefined or not ens[idx] then showVal idx
		else applyVal idx (roundInt v)
	)

	-- enquanto digita: aplica ao vivo sem reescrever o texto (o cursor não pula).
	-- O texto é arrumado (limites, arredondamento) ao sair do campo ou com Enter.
	fn typedField idx =
	(
		if not busy and ens[idx] do
		(
			local v = parseField idx
			if v != undefined do
			(
				v = amax mins[idx] (amin maxs[idx] (roundInt v))
				if v != vals[idx] do
				(
					vals[idx] = v
					sliders[idx].Invalidate()
					sliders[idx].Update()
					liveSet idx
				)
			)
		)
	)

	fn sldMouse idx e mode =
	(
		if ens[idx] do
		(
			if mode == #down do (drag = idx; recNext = true)
			if drag == idx do applyVal idx (xToVal idx e.X sliders[idx].Width)
		)
	)

	-- setas para cima/baixo: 1 (Shift: 10); no Gamma 0.05 (Shift: 0.25)
	fn fieldKey idx e =
	(
		local big = e.Shift
		local st = if (kindOf idx) == 4 then (if big then 25 else 5) else (if big then 10 else 1)
		case e.KeyValue of
		(
			13: (commitField idx; e.SuppressKeyPress = true; e.Handled = true)
			38: (recNext = true; applyVal idx (vals[idx] + st); e.Handled = true)
			40: (recNext = true; applyVal idx (vals[idx] - st); e.Handled = true)
		)
	)

	fn fieldFocus idx =
	(
		enableAccelerators = false
		focusTb = idx
		recNext = true
	)

	-- primeiro clique no campo seleciona o número inteiro, para digitar por cima (igual ao AeroCam)
	fn fieldMouseUp idx =
	(
		if focusTb == idx do
		(
			focusTb = 0
			try (if fields[idx].SelectionLength == 0 do fields[idx].SelectAll()) catch ()
		)
	)

	fn fieldLeave idx =
	(
		enableAccelerators = true
		commitField idx
	)

	---------------------------------------------------------- estado da janela

	fn setEnabled idx isOn =
	(
		ens[idx] = isOn
		ArtFH_setRO fields[idx] (not isOn)
		try
		(
			labels[idx].ForeColor = if isOn then (ArtFH_rgb 217 219 224) else (ArtFH_rgb 91 96 107)
			sliders[idx].Cursor = if isOn then (dotNetClass "System.Windows.Forms.Cursors").Hand else (dotNetClass "System.Windows.Forms.Cursors").Default
			sliders[idx].Invalidate()
		)
		catch ()
	)

	fn setGroupEnabled grp isOn hasT =
	(
		local first = if grp == #folhas then 1 else 5
		setEnabled first isOn
		setEnabled (first + 1) isOn
		-- saturação e gamma só valem para material com slot de translucência (VRayMtl não tem)
		setEnabled (first + 2) (isOn and hasT)
		setEnabled (first + 3) (isOn and hasT)
		try ((if grp == #folhas then hdL else hdF).ForeColor = if isOn then (ArtFH_rgb 126 156 255) else (ArtFH_rgb 91 96 107)) catch ()
	)

	-- "3 folhas, 1 flor" (sem a parte que for zero), no idioma escolhido
	fn countText nL nF =
	(
		local parts = #()
		if nL > 0 do append parts (ArtFH_N nL "folha")
		if nF > 0 do append parts (ArtFH_N nF "flor")
		if parts.count == 0 then (ArtFH_T "sem folhas nem flores") else (if parts.count == 1 then parts[1] else (parts[1] + ", " + parts[2]))
	)

	-- msg: #loaded (acabou de pegar), uma string (aviso extra) ou undefined
	fn updateStatus msg:undefined =
	(
		local nL = ArtFH_countGroup ArtFH_Units #folhas
		local nF = ArtFH_countGroup ArtFH_Units #flores
		local pendTxt = if pending.count > 0 then ("\n" + (ArtFH_N pending.count "sem translucência") + ".") else ""
		if ArtFH_SelGroup == undefined or ArtFH_Units.count == 0 then
		(
			if classof msg == String then setStatus msg #warn
			else if pending.count > 0 then setStatus ((ArtFH_T "Nenhuma folha ou flor com translucência.") + pendTxt) #warn
			else if ArtFH_Groups.count > 0 then setStatus (ArtFH_T "Clique num grupo da lista para ajustar, ou selecione objetos e clique em Pegar seleção.") #hint
			else setStatus (ArtFH_T "Selecione um Forest, scatter, proxy ou árvore e clique em Pegar seleção.") #hint
		)
		else
		(
			local sg = ArtFH_findGroup ArtFH_SelGroup
			local head = (if sg != undefined then sg.name else (ArtFH_F "Grupo {1}" #(ArtFH_SelGroup))) + ": "
			if msg == #loaded then setStatus (head + (ArtFH_loadedText nL nF) + "." + pendTxt) #result
			else if classof msg == String then setStatus (msg + "\n" + head + (countText nL nF) + ".") #warn
			else setStatus (head + (countText nL nF) + "." + pendTxt) #result
		)
	)

	-- mostra ou esconde o botão Criar translucência e desce o resto da janela
	fn updateCreateUI =
	(
		local show = pending.count > 0
		local dy = if show then createOff else 0
		try
		(
			btnCreate.Visible = show
			if show do
			(
				ArtFH_styleBtn btnCreate (ArtFH_F "Criar translucência a partir do diffuse ({1})" #(pending.count)) 2 8.5
				btnCreate.ForeColor = ArtFH_rgb 255 196 92
				local names = ""
				for i = 1 to (amin 12 pending.count) do names += "\n• " + pending[i][1].name
				if pending.count > 12 do names += "\n..."
				local tt = dotNetObject "System.Windows.Forms.ToolTip"
				tt.SetToolTip btnCreate ((ArtFH_T "Liga a translucência destes materiais usando o diffuse. Remover desfaz.") + names)
			)
			for i = 1 to movers.count do movers[i].pos = [movers[i].pos.x, moverY[i] + dy]
			ArtFH_Rollout.height = baseH + dy
		)
		catch ()
	)

	fn doRefresh msg:undefined =
	(
		local nL = ArtFH_countGroup ArtFH_Units #folhas
		local nF = ArtFH_countGroup ArtFH_Units #flores
		setGroupEnabled #folhas (nL > 0) (ArtFH_hasTrans #folhas)
		setGroupEnabled #flores (nF > 0) (ArtFH_hasTrans #flores)
		try
		(
			btnReset.Enabled = ArtFH_Units.count > 0
			btnReset.Text = ArtFH_T "Reset do grupo"
			btnRemove.Text = ArtFH_T (if ArtFH_SelGroup != undefined then "Remover grupo" else "Remover da seleção")
		)
		catch ()

		for g in #(#folhas, #flores) do
		(
			local first = if g == #folhas then 1 else 5
			vals[first] = ArtFH_currentHue g
			vals[first + 1] = ArtFH_currentStrength g
			vals[first + 2] = ArtFH_currentSat g
			vals[first + 3] = ArtFH_currentGamma g
		)
		for i = 1 to 8 do showVal i

		updateStatus msg:msg
		updateCreateUI()
	)

	fn pendingFrom r = (for x in r[2].noTransMats where ArtFH_canCreate x[1] collect x)

	---------------------------------------------------------- lista de grupos

	-- refaz a lista varrendo a cena e escolhe o grupo selId (se ainda existir)
	fn fillList selId =
	(
		ArtFH_buildGroups()
		local k = 0
		for i = 1 to ArtFH_Groups.count do if ArtFH_Groups[i].id == selId do k = i
		ArtFH_SelGroup = if k > 0 then selId else undefined
		ArtFH_Units = if k > 0 then ArtFH_Groups[k].units else #()
		local was = listBusy
		listBusy = true
		try
		(
			lstG.BeginUpdate()
			lstG.Items.Clear()
			for g in ArtFH_Groups do lstG.Items.Add g.name
			lstG.EndUpdate()
			lstG.SelectedIndex = k - 1
			-- o aviso de lista vazia fica por cima da lista; com grupos, sai da janela
			lbEmpty.pos = if ArtFH_Groups.count == 0 then [8, 158] else [-400, -400]
			lstG.Invalidate()
		)
		catch ()
		listBusy = was
	)

	-- desenho de cada linha: "Grupo 1   3 folhas, 1 flor" e, embaixo, os objetos de onde veio
	fn drawGroup e =
	(
		try
		(
			local i = e.Index + 1
			if i >= 1 and i <= ArtFH_Groups.count do
			(
				local g = ArtFH_Groups[i]
				local gr = e.Graphics
				local b = e.Bounds
				local isSel = lstG.SelectedIndex == e.Index
				local br = dotNetObject "System.Drawing.SolidBrush" (if isSel then (ArtFH_rgb 1 63 182) else (ArtFH_rgb 20 22 27))
				gr.FillRectangle br b
				-- linha separadora
				br.Color = ArtFH_rgb 30 34 43
				gr.FillRectangle br b.X (b.Bottom - 1) b.Width 1
				local nL = ArtFH_countGroup g.units #folhas
				local nF = ArtFH_countGroup g.units #flores
				local sf = dotNetObject "System.Drawing.StringFormat"
				sf.Trimming = (dotNetClass "System.Drawing.StringTrimming").EllipsisCharacter
				sf.FormatFlags = (dotNetClass "System.Drawing.StringFormatFlags").NoWrap
				local f1 = ArtFH_font 9 true
				local f2 = ArtFH_font 8.5 false
				local f3 = ArtFH_font 7.5 false
				br.Color = ArtFH_rgb 242 241 236
				-- nome à esquerda, contagem à direita
				local cnt = countText nL nF
				local cw = (gr.MeasureString cnt f2).Width + 4
				local sfR = dotNetObject "System.Drawing.StringFormat"
				sfR.Alignment = (dotNetClass "System.Drawing.StringAlignment").Far
				sfR.FormatFlags = (dotNetClass "System.Drawing.StringFormatFlags").NoWrap
				gr.DrawString g.name f1 br (dotNetObject "System.Drawing.RectangleF" (b.X + 8) (b.Y + 2) (b.Width - 22 - cw) 17) sf
				br.Color = if isSel then (ArtFH_rgb 217 219 224) else (ArtFH_rgb 126 156 255)
				gr.DrawString cnt f2 br (dotNetObject "System.Drawing.RectangleF" (b.X + 8) (b.Y + 3) (b.Width - 16) 17) sfR
				sfR.Dispose()
				local src = ""
				for nm in g.sources do src += (if src == "" then "" else ", ") + nm
				if src == "" do src = "-"
				br.Color = if isSel then (ArtFH_rgb 190 200 230) else (ArtFH_rgb 155 160 170)
				gr.DrawString src f3 br (dotNetObject "System.Drawing.RectangleF" (b.X + 8) (b.Y + 18) (b.Width - 16) 14) sf
				br.Dispose()
				sf.Dispose()
			)
		)
		catch ()
	)

	-- os sliders passam a editar o grupo escolhido
	fn chooseGroup idx =
	(
		if not listBusy do
		(
			busy = true
			local g = if idx >= 1 and idx <= ArtFH_Groups.count then ArtFH_Groups[idx] else undefined
			ArtFH_SelGroup = if g == undefined then undefined else g.id
			ArtFH_Units = if g == undefined then #() else g.units
			doRefresh()
			try (lstG.Invalidate()) catch ()
			busy = false
		)
	)

	-- lê os materiais dos objetos e põe os que ainda não têm grupo num grupo novo
	-- (ou em intoId). A aparência dos materiais não muda. Devolve o resultado do scan.
	fn pickNodes nodes intoId:undefined =
	(
		local msg = undefined
		local r = ArtFH_scanNodes nodes
		if r == #nosel then
		(
			pending = #()
			fillList ArtFH_SelGroup
		)
		else
		(
			ArtFH_PickNodes = for n in nodes where isValidNode n collect n
			pending = pendingFrom r
			ArtFH_buildGroups()
			local newU = for u in r[1] where (ArtFH_matGroup u.mat) == undefined collect u
			if newU.count > 0 then
			(
				local newMats = for u in newU collect u.mat
				-- só os objetos que trouxeram material novo
				local srcs = #()
				for n in ArtFH_PickNodes do
				(
					local has = false
					for u in (ArtFH_unitsOf #(n)) while not has do if (findItem newMats u.mat) > 0 do has = true
					if has do appendIfUnique srcs n.name
				)
				local dest = if intoId != undefined then (ArtFH_findGroup intoId) else undefined
				local id
				if dest != undefined then
				(
					-- materiais consertados pelo Criar translucência entram no grupo escolhido
					id = dest.id
					undo "Foliant: pegar seleção" on (ArtFH_moveToGroup newU dest extraSources:srcs)
				)
				else
				(
					-- grupo novo com o nome do primeiro objeto ("Forest_Arbustos", "Forest_Arbustos 2"...)
					id = ArtFH_nextGroupId()
					local nm = ArtFH_uniqueName (if srcs.count > 0 then srcs[1] else (ArtFH_F "Grupo {1}" #(id)))
					undo "Foliant: pegar seleção" on (ArtFH_tagGroup newU id nm srcs)
				)
				fillList id
				msg = #loaded
			)
			else if r[1].count > 0 then
			(
				-- tudo já estava em grupos: avisa e escolhe o primeiro
				local ids = #()
				for u in r[1] do appendIfUnique ids (ArtFH_matGroup u.mat)
				sort ids
				local txt = ""
				for i = 1 to ids.count do
				(
					local g = ArtFH_findGroup ids[i]
					txt += (if i == 1 then "" else (if i == ids.count then (ArtFH_T " e ") else ", ")) + (if g != undefined then g.name else (ids[i] as string))
				)
				msg = ArtFH_F (if ids.count == 1 then "Esses materiais já estão no grupo {1}." else "Esses materiais já estão nos grupos {1}.") #(txt)
				fillList ids[1]
			)
			else fillList ArtFH_SelGroup
		)
		doRefresh msg:msg
		r
	)

	-- depois de Ctrl+Z/refazer ou de abrir outra cena: refaz a lista e relê os valores
	fn refreshAll =
	(
		local was = busy
		busy = true
		fillList ArtFH_SelGroup
		-- um Ctrl+Z do Criar translucência traz de volta os materiais sem translucência
		if ArtFH_PickNodes.count > 0 do
		(
			local r = ArtFH_scanNodes ArtFH_PickNodes
			pending = if r == #nosel then #() else (pendingFrom r)
		)
		doRefresh()
		busy = was
	)

	---------------------------------------------------------- ações do grupo (botões e menu)

	-- volta os valores padrão no grupo escolhido. Parte sem Color Correction já está no padrão.
	fn doReset =
	(
		local grps = for grp in #(#folhas, #flores) where ArtFH_groupHasCC grp collect grp
		if grps.count > 0 do
			undo "Foliant Reset" on
				for grp in grps do ArtFH_applyGroup grp ArtFH_DefHue ArtFH_DefStr ArtFH_DefSat ArtFH_DefGamma
		doRefresh()
	)

	-- devolve o grupo escolhido ao original e tira o grupo da lista.
	-- Sem grupo escolhido: tira o Foliant dos materiais da seleção (inclusive de versões antigas).
	fn doRemove =
	(
		local units = ArtFH_Units
		local g = ArtFH_findGroup ArtFH_SelGroup
		if g == undefined do
		(
			units = #()
			local r = ArtFH_scan()
			if r != #nosel do units = r[1]
		)
		if units.count == 0 then
		(
			setStatus (ArtFH_T "Escolha um grupo na lista, ou selecione os objetos de onde quer tirar o Foliant.") #warn
			messageBox (ArtFH_T "Escolha um grupo na lista, ou selecione os objetos de onde quer tirar o Foliant.") title:"Foliant"
		)
		else
		(
			undo "Foliant Remover" on
			(
				ArtFH_removeUnits units
				ArtFH_untagGroup units
			)
			busy = true
			-- materiais que só tinham a translucência criada pelo Foliant voltam a ficar sem ela
			pending = #()
			fillList undefined
			doRefresh()
			busy = false
			setStatus (if g != undefined then (ArtFH_F "{1} removido. Os materiais voltaram ao original." #(g.name)) else (ArtFH_T "Removido. Os materiais voltaram ao original.")) #result
		)
	)

	-- seleciona na cena os objetos visíveis que usam materiais do grupo
	fn doSelectInScene =
	(
		local g = ArtFH_findGroup ArtFH_SelGroup
		if g != undefined do
		(
			local nodes = ArtFH_nodesUsing (for u in g.units collect u.mat)
			if nodes.count > 0 then
			(
				select nodes
				setStatus (ArtFH_F "{1} com materiais de {2}." #(ArtFH_N nodes.count "objeto selecionado", g.name)) #result
			)
			else setStatus (ArtFH_F "Nenhum objeto visível usa os materiais de {1}." #(g.name)) #warn
		)
	)

	-- objetos de fora de "except" que também usam os materiais (eles mudam junto)
	fn sharedNote mats except =
	(
		local outs = ArtFH_nodesUsing mats except:except
		if outs.count == 0 then ""
		else
		(
			local nm = ""
			for i = 1 to (amin 3 outs.count) do nm += (if i == 1 then "" else ", ") + outs[i].name
			if outs.count > 3 do nm += "..."
			ArtFH_F "\nAtenção: {1} ({2})." #(ArtFH_N outs.count "fora da seleção", nm)
		)
	)

	-- Adicionar seleção a este grupo: os materiais da seleção saem do grupo em que estavam e
	-- herdam os valores deste. Um Ctrl+Z desfaz tudo.
	fn doAddSelection =
	(
		local g = ArtFH_findGroup ArtFH_SelGroup
		local sel = selection as array
		if g != undefined do
		(
			if sel.count == 0 then setStatus (ArtFH_T "Selecione na cena os objetos cujos materiais devem entrar neste grupo.") #warn
			else
			(
				local units = ArtFH_unitsOf sel
				local moved = for u in units where (ArtFH_matGroup u.mat) != g.id collect u
				if units.count == 0 then setStatus (ArtFH_T "Nenhum material de folha ou flor com translucência na seleção.") #warn
				else if moved.count == 0 then setStatus (ArtFH_F "Esses materiais já estão em {1}." #(g.name)) #warn
				else
				(
					local mats = for u in moved collect u.mat
					local srcs = #()
					for n in sel do
					(
						local has = false
						for u in (ArtFH_unitsOf #(n)) while not has do if (findItem mats u.mat) > 0 do has = true
						if has do appendIfUnique srcs n.name
					)
					undo "Foliant: adicionar ao grupo" on (ArtFH_moveToGroup moved g extraSources:srcs)
					local note = sharedNote mats sel
					busy = true
					fillList g.id
					doRefresh()
					busy = false
					setStatus ((ArtFH_F "{1} para {2}." #(ArtFH_N moved.count "material movido", g.name)) + note) (if note == "" then #result else #warn)
				)
			)
		)
	)

	-- Juntar com: os materiais deste grupo vão para o destino e assumem os valores dele
	fn doMerge destId =
	(
		local g = ArtFH_findGroup ArtFH_SelGroup
		local dest = ArtFH_findGroup destId
		if g != undefined and dest != undefined and g.id != dest.id do
		(
			undo "Foliant: juntar grupos" on (ArtFH_moveToGroup g.units dest extraSources:g.sources)
			busy = true
			fillList dest.id
			doRefresh()
			busy = false
			setStatus (ArtFH_F "{1} foi juntado com {2}. Os materiais assumiram os valores de {2}." #(g.name, dest.name)) #result
		)
	)

	---------------------------------------------------------- renomear no lugar

	fn startRename =
	(
		local g = ArtFH_findGroup ArtFH_SelGroup
		local k = lstG.SelectedIndex
		if g != undefined and k >= 0 do
		(
			local row = k - lstG.TopIndex
			if row >= 0 and row <= 2 do
			(
				renameId = g.id
				tbRename.Text = g.name
				tbRename.pos = [lstG.pos.x + 4, lstG.pos.y + row * 34 + 2]
				enableAccelerators = false
				tbRename.Focus()
				tbRename.SelectAll()
			)
		)
	)

	fn endRename ok =
	(
		if renameId != undefined do
		(
			local g = ArtFH_findGroup renameId
			local nm = trimLeft (trimRight tbRename.Text)
			renameId = undefined
			tbRename.pos = [-400, -400]
			enableAccelerators = true
			if ok and g != undefined and nm != "" and nm != g.name do
			(
				nm = ArtFH_uniqueName nm exceptId:g.id
				undo "Foliant: renomear grupo" on (ArtFH_renameGroup g nm)
				fillList g.id
				updateStatus()
			)
			try (lstG.Focus(); lstG.Invalidate()) catch ()
		)
	)

	---------------------------------------------------------- menu do clique direito

	fn menuAction tag =
	(
		case of
		(
			(tag == "rename"): startRename()
			(tag == "select"): doSelectInScene()
			(tag == "add"): doAddSelection()
			(tag == "reset"): doReset()
			(tag == "remove"): doRemove()
			(matchPattern tag pattern:"merge:*"): doMerge ((substring tag 7 -1) as integer)
		)
	)

	fn menuItem owner txt tag =
	(
		local it = dotNetObject "System.Windows.Forms.ToolStripMenuItem" txt
		it.Tag = tag
		it.ForeColor = ArtFH_rgb 217 219 224
		dotNet.addEventHandler it "Click" ArtFH_menuClick
		owner.Items.Add it
		it
	)

	fn showMenu x y =
	(
		local g = ArtFH_findGroup ArtFH_SelGroup
		if g != undefined do
		(
			local rnd = ArtFH_darkRenderer()
			local cms = dotNetObject "System.Windows.Forms.ContextMenuStrip"
			cms.ShowImageMargin = false
			cms.Font = ArtFH_font 9 false
			cms.BackColor = ArtFH_rgb 20 22 27
			if rnd != undefined do cms.Renderer = rnd
			menuItem cms (ArtFH_T "Renomear") "rename"
			menuItem cms (ArtFH_T "Selecionar na cena") "select"
			menuItem cms (ArtFH_T "Adicionar seleção a este grupo") "add"
			local join = dotNetObject "System.Windows.Forms.ToolStripMenuItem" (ArtFH_T "Juntar com")
			join.ForeColor = ArtFH_rgb 217 219 224
			local others = for o in ArtFH_Groups where o.id != g.id collect o
			if others.count == 0 then join.Enabled = false
			else
			(
				for o in others do
				(
					local it = dotNetObject "System.Windows.Forms.ToolStripMenuItem" o.name
					it.Tag = "merge:" + (o.id as string)
					it.ForeColor = ArtFH_rgb 217 219 224
					dotNet.addEventHandler it "Click" ArtFH_menuClick
					join.DropDownItems.Add it
				)
				join.DropDown.BackColor = ArtFH_rgb 20 22 27
				if rnd != undefined do join.DropDown.Renderer = rnd
				try (join.DropDown.ShowImageMargin = false) catch ()
			)
			cms.Items.Add join
			cms.Items.Add (dotNetObject "System.Windows.Forms.ToolStripSeparator")
			menuItem cms (ArtFH_T "Reset do grupo") "reset"
			menuItem cms (ArtFH_T "Remover grupo") "remove"
			dotNet.setLifetimeControl cms #dotnet
			curMenu = cms
			cms.Show lstG (dotNetObject "System.Drawing.Point" x y)
		)
	)

	---------------------------------------------------------- faixa "Conheça outros plugins"

	-- desenhada à mão (como os sliders): azul Artifice, logo branca no tamanho original,
	-- duas linhas de texto e a seta. Com o mouse em cima, o azul do hover do AeroCam.
	fn paintPromo e =
	(
		try
		(
			local g = e.Graphics
			g.SmoothingMode = (dotNetClass "System.Drawing.Drawing2D.SmoothingMode").AntiAlias
			g.TextRenderingHint = (dotNetClass "System.Drawing.Text.TextRenderingHint").ClearTypeGridFit
			local w = pbPromo.Width
			local h = pbPromo.Height
			local br = dotNetObject "System.Drawing.SolidBrush" (if promoHover then (ArtFH_rgb 10 79 209) else (ArtFH_rgb 1 63 182))
			g.FillRectangle br 0 0 w h
			-- logo (82x24, sem esticar)
			if promoLogo != undefined do g.DrawImage promoLogo 16 ((h - promoLogo.Height) / 2) promoLogo.Width promoLogo.Height
			-- separador fino
			br.Color = (dotNetClass "System.Drawing.Color").FromArgb 70 255 255 255
			g.FillRectangle br 112 16 1 (h - 32)
			-- textos
			local sf = dotNetObject "System.Drawing.StringFormat"
			sf.Trimming = (dotNetClass "System.Drawing.StringTrimming").EllipsisCharacter
			br.Color = ArtFH_rgb 255 255 255
			g.DrawString (ArtFH_T "Conheça outros plugins da Artifice Studio") (ArtFH_font 10 true) br (dotNetObject "System.Drawing.RectangleF" 124 11 (w - 124 - 34) 38) sf
			br.Color = ArtFH_rgb 200 214 255
			g.DrawString (ArtFH_T "AeroCam, Relumi e mais") (ArtFH_font 8.5 false) br (dotNetObject "System.Drawing.RectangleF" 124 50 (w - 124 - 34) 16) sf
			-- seta
			br.Color = ArtFH_rgb 255 255 255
			local sfC = dotNetObject "System.Drawing.StringFormat"
			sfC.Alignment = (dotNetClass "System.Drawing.StringAlignment").Center
			sfC.LineAlignment = (dotNetClass "System.Drawing.StringAlignment").Center
			local ax = if promoHover then (w - 30) else (w - 33)
			g.DrawString "→" (ArtFH_font 16 true) br (dotNetObject "System.Drawing.RectangleF" ax 0 28 h) sfC
			sf.Dispose()
			sfC.Dispose()
			br.Dispose()
		)
		catch ()
	)

	---------------------------------------------------------- textos (trocam ao vivo com o idioma)

	-- rodapé: versão em cinza ou, com versão nova, o aviso em âmbar (clique abre o download)
	fn applyFooter =
	(
		try
		(
			local upd = ArtFH_UpdVer != ""
			lbVer.Text = if upd then (ArtFH_F "Nova versão {1} disponível ↗" #(ArtFH_UpdVer)) else (ArtFH_F "Foliant v{1} · grátis · Artifice Studio" #(ArtFH_Version))
			lbVer.ForeColor = if upd then (ArtFH_rgb 255 196 92) else (ArtFH_rgb 155 160 170)
			lbVer.Cursor = if upd then (dotNetClass "System.Windows.Forms.Cursors").Hand else (dotNetClass "System.Windows.Forms.Cursors").Default
			if ttMain != undefined do ttMain.SetToolTip lbVer (if upd then (ArtFH_T "Abre a página para baixar a versão nova.") else "")
		)
		catch ()
	)

	-- manual: true no botão (o resultado vai para a linha de status); false na checagem diária, silenciosa
	fn beginUpdCheck manual =
	(
		if ArtFH_startUpdCheck() then
		(
			updManual = manual
			updTicks = 0
			if manual do setStatus (ArtFH_T "Procurando atualização...") #hint
			try (btnUpd.Enabled = false) catch ()
			updTimer.active = true
		)
		else if manual do setStatus (ArtFH_T "Não deu para procurar atualização agora (sem internet?).") #warn
	)

	fn applyTexts =
	(
		try
		(
			btnApply.Text = ArtFH_T "Pegar seleção"
			btnReset.Text = ArtFH_T "Reset do grupo"
			btnRemove.Text = ArtFH_T (if ArtFH_SelGroup != undefined then "Remover grupo" else "Remover da seleção")
			btnLang.Text = ArtFH_LangCodes[ArtFH_Lang]
			hdL.Text = ArtFH_T "FOLHAS"
			hdF.Text = ArtFH_T "FLORES (PÉTALAS)"
			local names = #("Hue (-180 a 180)", "Translucência (%)", "Saturação da translucência", "Gamma da translucência (+ luz)")
			for i = 1 to 8 do labels[i].Text = ArtFH_T names[kindOf i]
			applyFooter()
			lbEmpty.Text = ArtFH_T "Nenhum grupo ainda.\nSelecione objetos e clique em Pegar seleção."
			if ttMain == undefined do
			(
				ttMain = dotNetObject "System.Windows.Forms.ToolTip"
				ttMain.AutoPopDelay = 12000
			)
			local tt = ttMain
			tt.SetToolTip pbPromo (ArtFH_T "Abre artificestudio.com.br/plugins no navegador.")
			tt.SetToolTip btnLang (ArtFH_T "Idioma: clique para trocar (EN · PT · ES · RU).")
			tt.SetToolTip btnUpd (ArtFH_T "Procurar atualização")
			tt.SetToolTip lbVer (if ArtFH_UpdVer != "" then (ArtFH_T "Abre a página para baixar a versão nova.") else "")
			tt.SetToolTip btnApply (ArtFH_T "Cria um grupo com os materiais de folha e flor da seleção que ainda não estão em nenhum grupo.\nNão muda a aparência: os sliders é que aplicam, ao vivo, no grupo escolhido na lista.")
			tt.SetToolTip lstG (ArtFH_T "Clique num grupo para os sliders, o Reset e o Remover agirem só nele.\nDuplo clique renomeia. Clique direito: renomear, selecionar na cena, adicionar a seleção, juntar com outro grupo, reset e remover.\nO grupo é por material: se dois objetos usam o mesmo material, ajustar um ajusta o outro.")
			tt.SetToolTip btnReset (ArtFH_T "Volta o grupo escolhido para hue 0, translucência 100%, saturação 0 e gamma 1.00 (mantém o Color Correction).")
			tt.SetToolTip btnRemove (ArtFH_T "Devolve os materiais do grupo escolhido ao original e tira o grupo da lista.\nSem grupo escolhido: tira o Foliant dos materiais da seleção.")
			local tips = #( \
				"Gira a cor do diffuse e da translucência. Arraste; duplo clique volta a 0.", \
				"Quanto de luz atravessa a folha (fração/nível). Duplo clique volta a 100%.", \
				"Só na translucência: acima de 0 a luz que atravessa a folha fica mais colorida. Duplo clique volta a 0.", \
				"Só na translucência: acima de 1.00 o mapa clareia e a luz que atravessa fica mais forte; abaixo de 1.00 escurece. Duplo clique volta a 1.00.")
			for i = 1 to 8 do
			(
				tt.SetToolTip sliders[i] (ArtFH_T tips[kindOf i])
				tt.SetToolTip labels[i] (ArtFH_T tips[kindOf i])
			)
			pbPromo.Invalidate()
		)
		catch (format "Foliant: textos (%).\n" (getCurrentException()))
	)

	---------------------------------------------------------- abrir / fechar

	on ArtFH_Rollout open do
	(
		busy = true
		sliders = #(sl1, sl2, sl3, sl4, sl5, sl6, sl7, sl8)
		fields = #(tb1, tb2, tb3, tb4, tb5, tb6, tb7, tb8)
		labels = #(lb1, lb2, lb3, lb4, lb5, lb6, lb7, lb8)
		movers = #(hdL, lb1, tb1, sl1, lb2, tb2, sl2, lb3, tb3, sl3, lb4, tb4, sl4, lb5, tb5, sl5, lb6, tb6, sl6, lb7, tb7, sl7, lb8, tb8, sl8, hdF, btnReset, btnRemove, pbPromo, lnFoot, lbVer, btnUpd, btnLang)
		moverY = for c in movers collect c.pos.y
		cBg = ArtFH_rgb 12 14 19
		cTrack = ArtFH_rgb 42 47 58
		cFill = ArtFH_rgb 1 63 182
		cFillOff = ArtFH_rgb 30 34 43
		cKnob = ArtFH_rgb 242 241 236
		cKnobOff = ArtFH_rgb 91 96 107
		cTick = ArtFH_rgb 91 96 107
		try
		(
			local zoom = (dotNetClass "System.Windows.Forms.PictureBoxSizeMode").Zoom
			pnlBg.BackColor = cBg
			pnlBg.TabStop = false
			pbHdr.SizeMode = zoom
			pbHdr.BackColor = cBg
			pbPromo.BackColor = ArtFH_rgb 1 63 182
			pbPromo.Cursor = (dotNetClass "System.Windows.Forms.Cursors").Hand
			lnFoot.BackColor = cTrack
			lbStatus.AutoSize = false
			lbStatus.UseMnemonic = false
			lbStatus.BackColor = cBg
			lbStatus.Font = ArtFH_font 8.5 false
			for s in sliders do s.BackColor = cBg
			-- lista de grupos: mesmo painel escuro com borda das listas do AeroCam
			lstG.DrawMode = (dotNetClass "System.Windows.Forms.DrawMode").OwnerDrawFixed
			lstG.ItemHeight = 34
			lstG.IntegralHeight = false
			lstG.BackColor = ArtFH_rgb 20 22 27
			lstG.ForeColor = ArtFH_rgb 217 219 224
			lstG.BorderStyle = (dotNetClass "System.Windows.Forms.BorderStyle").FixedSingle
			lstG.Cursor = (dotNetClass "System.Windows.Forms.Cursors").Hand
			tbRename.BackColor = ArtFH_rgb 20 22 27
			tbRename.ForeColor = ArtFH_rgb 242 241 236
			tbRename.BorderStyle = (dotNetClass "System.Windows.Forms.BorderStyle").FixedSingle
			tbRename.Font = ArtFH_font 9 true
			lbEmpty.AutoSize = false
			lbEmpty.UseMnemonic = false
			lbEmpty.BackColor = ArtFH_rgb 20 22 27
			lbEmpty.ForeColor = ArtFH_rgb 91 96 107
			lbEmpty.BorderStyle = (dotNetClass "System.Windows.Forms.BorderStyle").FixedSingle
			lbEmpty.Font = ArtFH_font 8.5 false
			lbEmpty.TextAlign = (dotNetClass "System.Drawing.ContentAlignment").MiddleCenter
		)
		catch ()
		-- ordem de cima para baixo: caixa de renomear e aviso de lista vazia > lista > fundo
		ArtFH_sendToBack lstG
		ArtFH_sendToBack pnlBg
		ArtFH_setImage pbHdr "header.png"
		promoLogo = ArtFH_loadImage "artifice_logo_branco.png"

		ArtFH_styleBtn btnApply (ArtFH_T "Pegar seleção") 1 11
		ArtFH_styleBtn btnCreate (ArtFH_T "Criar translucência a partir do diffuse") 2 8.5
		ArtFH_styleBtn btnReset "Reset" 2 8.5
		ArtFH_styleBtn btnRemove "Remover" 2 8.5
		ArtFH_styleBtn btnLang "EN" 2 8
		ArtFH_styleBtn btnUpd "↻" 2 10
		try (btnUpd.Padding = dotNetObject "System.Windows.Forms.Padding" 0) catch ()
		ArtFH_evalUpdate()

		ArtFH_initLabel hdL "FOLHAS" 3
		ArtFH_initLabel hdF "FLORES (PÉTALAS)" 3
		local names = #("Hue (-180 a 180)", "Translucência (%)", "Saturação da translucência", "Gamma da translucência (+ luz)")
		for i = 1 to 8 do ArtFH_initLabel labels[i] names[kindOf i] 1
		for tb in fields do ArtFH_initNum tb

		ArtFH_initLabel lbVer ("Foliant v" + ArtFH_Version + " · grátis · Artifice Studio") 2

		applyTexts()
		-- checagem diária, silenciosa e em segundo plano
		if ArtFH_needUpdCheck() do beginUpdCheck false

		ArtFH_PickNodes = #()
		pending = #()
		-- a lista vem dos materiais da cena (o número do grupo fica neles)
		fillList ArtFH_SelGroup
		doRefresh()
		callbacks.removeScripts id:#ArtFH
		callbacks.addScript #sceneUndo "try (ArtFH_Rollout.refreshAll()) catch ()" id:#ArtFH
		callbacks.addScript #sceneRedo "try (ArtFH_Rollout.refreshAll()) catch ()" id:#ArtFH
		for ev in #(#filePostOpen, #systemPostNew, #systemPostReset) do
			callbacks.addScript ev "try (ArtFH_SelGroup = undefined; ArtFH_PickNodes = #(); ArtFH_Rollout.pending = #(); ArtFH_Rollout.refreshAll()) catch ()" id:#ArtFH
		busy = false
	)

	on ArtFH_Rollout close do
	(
		callbacks.removeScripts id:#ArtFH
		ArtFH_Units = #()
		ArtFH_PickNodes = #()
		enableAccelerators = true
		ArtFH_setImage pbHdr ""
		try (if promoLogo != undefined do promoLogo.Dispose()) catch ()
		promoLogo = undefined
		updTimer.active = false
	)

	---------------------------------------------------------- botões

	-- cria um grupo com os materiais novos da seleção (a aparência não muda)
	on btnApply Click do
	(
		local sel = selection as array
		if sel.count == 0 then
		(
			setStatus (ArtFH_T "Nada selecionado. Selecione o Forest, scatter, proxy ou árvore que você quer ajustar.") #warn
			messageBox (ArtFH_T "Selecione o Forest, scatter, proxy ou árvore que você quer ajustar.") title:"Foliant"
		)
		else
		(
			busy = true
			local r = pickNodes sel
			busy = false
			if r != #nosel and r[1].count == 0 do
			(
				if pending.count == 0 do setStatus (ArtFH_T "Nenhum material translúcido de folha ou flor na seleção.") #warn
				messageBox (ArtFH_reasons r) title:"Foliant"
			)
		)
	)

	on lstG DrawItem s e do drawGroup e
	on lstG SelectedIndexChanged s e do chooseGroup (lstG.SelectedIndex + 1)
	-- duplo clique renomeia; clique direito abre o menu do grupo
	on lstG DoubleClick s e do startRename()
	on lstG MouseUp s e do
	(
		if e.Button == (dotNetClass "System.Windows.Forms.MouseButtons").Right do
		(
			local i = lstG.IndexFromPoint e.X e.Y
			if i >= 0 do
			(
				if lstG.SelectedIndex != i then lstG.SelectedIndex = i
				showMenu e.X e.Y
			)
		)
	)
	on tbRename KeyDown s e do (if e.KeyValue == 13 or e.KeyValue == 27 do (e.SuppressKeyPress = true; e.Handled = true))
	on tbRename KeyUp s e do
	(
		if e.KeyValue == 13 then endRename true
		else if e.KeyValue == 27 do endRename false
	)
	on tbRename LostFocus do endRename true

	-- liga a translucência a partir do diffuse; os materiais consertados entram no grupo escolhido
	-- (ou num grupo novo). Um Ctrl+Z desfaz as duas coisas. O hue só entra quando um slider se mexer.
	on btnCreate Click do
	(
		if pending.count > 0 do
		(
			local made = 0
			busy = true
			undo "Foliant: criar translucência" on
			(
				for x in pending do if ArtFH_createTrans x[1] do made += 1
				pickNodes (if ArtFH_PickNodes.count > 0 then ArtFH_PickNodes else (selection as array)) intoId:ArtFH_SelGroup
			)
			busy = false
			if made > 0 do setStatus ((ArtFH_F "Translucência criada em {1}." #(ArtFH_N made "material")) + "\n" + lbStatus.Text) #result
		)
	)

	on btnReset Click do doReset()

	-- atualização: o botão procura na hora; o timer espera a resposta (até 15 s) sem travar a janela
	on btnUpd Click do beginUpdCheck true
	on updTimer tick do
	(
		updTicks += 1
		local st = ArtFH_pollUpdCheck()
		if st != #wait or updTicks > 60 do
		(
			updTimer.active = false
			try (btnUpd.Enabled = true) catch ()
			ArtFH_evalUpdate()
			applyFooter()
			if updManual do
			(
				if st != #ok then setStatus (ArtFH_T "Não deu para procurar atualização agora (sem internet?).") #warn
				else if ArtFH_UpdVer != "" then setStatus (ArtFH_F "Nova versão {1} disponível. Clique no rodapé para baixar." #(ArtFH_UpdVer)) #result
				else setStatus (ArtFH_F "Você já tem a versão mais nova (v{1})." #(ArtFH_Version)) #result
			)
		)
	)
	on lbVer Click do (if ArtFH_UpdVer != "" do ArtFH_openUpdate())

	-- idioma: EN > PT > ES > RU > EN. Os textos trocam na hora, sem fechar a janela.
	on btnLang Click do
	(
		ArtFH_setLang (((mod ArtFH_Lang 4) as integer) + 1)
		busy = true
		applyTexts()
		fillList ArtFH_SelGroup
		doRefresh()
		busy = false
	)
	on btnRemove Click do doRemove()

	on pbPromo Paint s e do paintPromo e
	on pbPromo MouseEnter s e do (promoHover = true; pbPromo.Invalidate())
	on pbPromo MouseLeave s e do (promoHover = false; pbPromo.Invalidate())
	on pbPromo Click s e do (try (shellLaunch "https://artificestudio.com.br/plugins" "") catch ())

	---------------------------------------------------------- sliders e campos

	on sl1 Paint s e do paintSlider 1 e
	on sl1 MouseDown s e do sldMouse 1 e #down
	on sl1 MouseMove s e do sldMouse 1 e #move
	on sl1 MouseUp s e do drag = 0
	on sl1 DoubleClick s e do applyVal 1 defs[1]
	on tb1 KeyDown s e do fieldKey 1 e
	-- o Max costuma ficar com o Enter (KeyDown não chega); o KeyUp chega
	on tb1 KeyUp s e do (if e.KeyValue == 13 do (commitField 1; fields[1].SelectAll()))
	on tb1 TextChanged s e do typedField 1
	on tb1 GotFocus do fieldFocus 1
	on tb1 MouseUp do fieldMouseUp 1
	on tb1 LostFocus do fieldLeave 1

	on sl2 Paint s e do paintSlider 2 e
	on sl2 MouseDown s e do sldMouse 2 e #down
	on sl2 MouseMove s e do sldMouse 2 e #move
	on sl2 MouseUp s e do drag = 0
	on sl2 DoubleClick s e do applyVal 2 defs[2]
	on tb2 KeyDown s e do fieldKey 2 e
	-- o Max costuma ficar com o Enter (KeyDown não chega); o KeyUp chega
	on tb2 KeyUp s e do (if e.KeyValue == 13 do (commitField 2; fields[2].SelectAll()))
	on tb2 TextChanged s e do typedField 2
	on tb2 GotFocus do fieldFocus 2
	on tb2 MouseUp do fieldMouseUp 2
	on tb2 LostFocus do fieldLeave 2

	on sl3 Paint s e do paintSlider 3 e
	on sl3 MouseDown s e do sldMouse 3 e #down
	on sl3 MouseMove s e do sldMouse 3 e #move
	on sl3 MouseUp s e do drag = 0
	on sl3 DoubleClick s e do applyVal 3 defs[3]
	on tb3 KeyDown s e do fieldKey 3 e
	-- o Max costuma ficar com o Enter (KeyDown não chega); o KeyUp chega
	on tb3 KeyUp s e do (if e.KeyValue == 13 do (commitField 3; fields[3].SelectAll()))
	on tb3 TextChanged s e do typedField 3
	on tb3 GotFocus do fieldFocus 3
	on tb3 MouseUp do fieldMouseUp 3
	on tb3 LostFocus do fieldLeave 3

	on sl4 Paint s e do paintSlider 4 e
	on sl4 MouseDown s e do sldMouse 4 e #down
	on sl4 MouseMove s e do sldMouse 4 e #move
	on sl4 MouseUp s e do drag = 0
	on sl4 DoubleClick s e do applyVal 4 defs[4]
	on tb4 KeyDown s e do fieldKey 4 e
	-- o Max costuma ficar com o Enter (KeyDown não chega); o KeyUp chega
	on tb4 KeyUp s e do (if e.KeyValue == 13 do (commitField 4; fields[4].SelectAll()))
	on tb4 TextChanged s e do typedField 4
	on tb4 GotFocus do fieldFocus 4
	on tb4 MouseUp do fieldMouseUp 4
	on tb4 LostFocus do fieldLeave 4

	on sl5 Paint s e do paintSlider 5 e
	on sl5 MouseDown s e do sldMouse 5 e #down
	on sl5 MouseMove s e do sldMouse 5 e #move
	on sl5 MouseUp s e do drag = 0
	on sl5 DoubleClick s e do applyVal 5 defs[5]
	on tb5 KeyDown s e do fieldKey 5 e
	-- o Max costuma ficar com o Enter (KeyDown não chega); o KeyUp chega
	on tb5 KeyUp s e do (if e.KeyValue == 13 do (commitField 5; fields[5].SelectAll()))
	on tb5 TextChanged s e do typedField 5
	on tb5 GotFocus do fieldFocus 5
	on tb5 MouseUp do fieldMouseUp 5
	on tb5 LostFocus do fieldLeave 5

	on sl6 Paint s e do paintSlider 6 e
	on sl6 MouseDown s e do sldMouse 6 e #down
	on sl6 MouseMove s e do sldMouse 6 e #move
	on sl6 MouseUp s e do drag = 0
	on sl6 DoubleClick s e do applyVal 6 defs[6]
	on tb6 KeyDown s e do fieldKey 6 e
	-- o Max costuma ficar com o Enter (KeyDown não chega); o KeyUp chega
	on tb6 KeyUp s e do (if e.KeyValue == 13 do (commitField 6; fields[6].SelectAll()))
	on tb6 TextChanged s e do typedField 6
	on tb6 GotFocus do fieldFocus 6
	on tb6 MouseUp do fieldMouseUp 6
	on tb6 LostFocus do fieldLeave 6

	on sl7 Paint s e do paintSlider 7 e
	on sl7 MouseDown s e do sldMouse 7 e #down
	on sl7 MouseMove s e do sldMouse 7 e #move
	on sl7 MouseUp s e do drag = 0
	on sl7 DoubleClick s e do applyVal 7 defs[7]
	on tb7 KeyDown s e do fieldKey 7 e
	-- o Max costuma ficar com o Enter (KeyDown não chega); o KeyUp chega
	on tb7 KeyUp s e do (if e.KeyValue == 13 do (commitField 7; fields[7].SelectAll()))
	on tb7 TextChanged s e do typedField 7
	on tb7 GotFocus do fieldFocus 7
	on tb7 MouseUp do fieldMouseUp 7
	on tb7 LostFocus do fieldLeave 7

	on sl8 Paint s e do paintSlider 8 e
	on sl8 MouseDown s e do sldMouse 8 e #down
	on sl8 MouseMove s e do sldMouse 8 e #move
	on sl8 MouseUp s e do drag = 0
	on sl8 DoubleClick s e do applyVal 8 defs[8]
	on tb8 KeyDown s e do fieldKey 8 e
	-- o Max costuma ficar com o Enter (KeyDown não chega); o KeyUp chega
	on tb8 KeyUp s e do (if e.KeyValue == 13 do (commitField 8; fields[8].SelectAll()))
	on tb8 TextChanged s e do typedField 8
	on tb8 GotFocus do fieldFocus 8
	on tb8 MouseUp do fieldMouseUp 8
	on tb8 LostFocus do fieldLeave 8
)

createDialog ArtFH_Rollout 360 886 bgcolor:(color 12 14 19) fgcolor:(color 242 241 236)
