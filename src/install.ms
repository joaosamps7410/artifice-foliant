/*
	Instalador do Foliant (Artifice Studio Tools). Antes o script se chamava Forest Hue.
	Segue o padrão dos outros scripts da Artifice (AeroCam, Relumi AI, Decay):
	- script em        <scripts do usuário>\Foliant\
	- botão na barra   "Artifice Studio Tools" (<scripts do usuário>\ArtificeStudioTools\tools\Foliant.tool.json)
	- macroScript      categoria "Artifice Studio Tools", com ícone em <usericons>\Dark|Light\Foliant\
	A barra compartilhada (artifice_toolbar.py + startup) só é copiada se ainda não existir.

	Se o Forest Hue estiver instalado, ele sai: o botão some da barra, a pasta scripts\ForestHue
	é apagada e o macroScript antigo passa a abrir o Foliant (com o ícone novo), para que um botão
	do Forest Hue que a pessoa tenha posto noutra toolbar continue funcionando.

	Idioma das mensagens (e da dica do botão): o mesmo do Foliant, guardado em <plugcfg>\Foliant.ini;
	na primeira instalação, o do 3ds Max (PTB) ou do Windows (pt, es, ru), senão inglês.
*/
(
	local src = getFilenamePath (getSourceFileName())
	local us = getDir #userScripts
	local failed = #()

	-- idioma: 1 EN, 2 PT, 3 ES, 4 RU
	local lang = 0
	try (lang = (getINISetting ((getDir #plugcfg) + "\\Foliant.ini") "Foliant" "lang") as integer) catch ()
	if lang == undefined or lang < 1 or lang > 4 do
	(
		lang = 1
		if (try (toUpper ((sysInfo.getMaxLanguage())[2] as string)) catch ("")) == "PTB" then lang = 2
		else
		(
			local ci = dotNetClass "System.Globalization.CultureInfo"
			for w in #((try (ci.InstalledUICulture.TwoLetterISOLanguageName) catch ("")), (try (ci.CurrentCulture.TwoLetterISOLanguageName) catch (""))) while lang == 1 do
				lang = case (toLower w) of ("pt": 2; "es": 3; "ru": 4; default: 1)
		)
	)
	local T = #( \
		#("Foliant installed.\n\n", "Foliant instalado.\n\n", "Foliant instalado.\n\n", "Foliant установлен.\n\n"), \
		#("The button is on the Artifice Studio Tools toolbar at the top of the screen (blue and green leaf icon).\n", \
		  "O botão está na barra Artifice Studio Tools, no topo da tela (ícone da folha azul e verde).\n", \
		  "El botón está en la barra Artifice Studio Tools, arriba en la pantalla (icono de la hoja azul y verde).\n", \
		  "Кнопка находится на панели Artifice Studio Tools вверху экрана (сине-зелёный лист).\n"), \
		#("Restart 3ds Max to see the button on the Artifice Studio Tools toolbar.\n", \
		  "Reabra o 3ds Max para ver o botão na barra Artifice Studio Tools.\n", \
		  "Reinicia 3ds Max para ver el botón en la barra Artifice Studio Tools.\n", \
		  "Перезапустите 3ds Max, чтобы увидеть кнопку на панели Artifice Studio Tools.\n"), \
		#("You can also add the button to any toolbar: Customize > Customize User Interface > category Artifice Studio Tools.\n\n", \
		  "Você também pode pôr o botão em qualquer toolbar: Customize > Customize User Interface > categoria Artifice Studio Tools.\n\n", \
		  "También puedes poner el botón en cualquier barra: Customize > Customize User Interface > categoría Artifice Studio Tools.\n\n", \
		  "Кнопку можно добавить на любую панель: Customize > Customize User Interface > категория Artifice Studio Tools.\n\n"), \
		#("If you used Forest Hue: it was replaced by Foliant, and the adjustments made with it still work.", \
		  "Se você usava o Forest Hue: ele foi substituído pelo Foliant, e os ajustes feitos com ele continuam valendo.", \
		  "Si usabas Forest Hue: fue reemplazado por Foliant y los ajustes hechos con él siguen valiendo.", \
		  "Если вы пользовались Forest Hue: он заменён на Foliant, сделанные в нём настройки сохраняются."), \
		#("Could not copy:\n", "Não deu para copiar:\n", "No se pudo copiar:\n", "Не удалось скопировать:\n"), \
		#("\nClose 3ds Max, open it again as administrator and run the .mzp again.", \
		  "\nFeche o 3ds Max, abra de novo como administrador e rode o .mzp outra vez.", \
		  "\nCierra 3ds Max, ábrelo de nuevo como administrador y ejecuta el .mzp otra vez.", \
		  "\nЗакройте 3ds Max, откройте его от имени администратора и запустите .mzp ещё раз."), \
		#("Foliant: color and translucency of leaves and flowers", "Foliant: cor e translucência das folhas e flores", \
		  "Foliant: color y translucidez de hojas y flores", "Foliant: цвет и просвечивание листьев и цветов"), \
		#("Foliant (formerly Forest Hue)", "Foliant (antes Forest Hue)", "Foliant (antes Forest Hue)", "Foliant (ранее Forest Hue)"), \
		#("Forest Hue (now Foliant)", "Forest Hue (agora Foliant)", "Forest Hue (ahora Foliant)", "Forest Hue (теперь Foliant)"))
	fn tx T i lang = T[i][lang]

	fn copyOver s d failed =
	(
		if doesFileExist d do deleteFile d
		if not (copyFile s d) do append failed (filenameFromPath d)
	)
	fn copyIfMissing s d failed =
	(
		if not (doesFileExist d) do
			if not (copyFile s d) do append failed (filenameFromPath d)
	)

	-- 0. fecha a janela, se estiver aberta (do Forest Hue ou do Foliant: é a mesma)
	try (destroyDialog ArtFH_Rollout) catch ()

	-- 1. tira o Forest Hue antigo
	local barDir = us + "\\ArtificeStudioTools\\"
	for f in #("ForestHue.tool.json", "ForestHue_icon.png", "ForestHue_icon@2x.png") do
		if doesFileExist (barDir + "tools\\" + f) do deleteFile (barDir + "tools\\" + f)
	local oldDir = us + "\\ForestHue"
	if doesFileExist oldDir do
		try ((dotNetClass "System.IO.Directory").Delete oldDir true) catch ()

	-- 2. o script
	local flDir = us + "\\Foliant\\"
	makeDir flDir all:true
	for f in #("Foliant.ms", "header.png", "artifice_logo_branco.png") do
		copyOver (src + "Foliant\\" + f) (flDir + f) failed

	-- 3. a barra Artifice Studio Tools (compartilhada com os outros scripts)
	makeDir (barDir + "tools") all:true
	copyIfMissing (src + "ArtificeStudioTools\\artifice_toolbar.py") (barDir + "artifice_toolbar.py") failed
	for f in #("Foliant.tool.json", "Foliant_icon.png", "Foliant_icon@2x.png") do
		copyOver (src + "ArtificeStudioTools\\tools\\" + f) (barDir + "tools\\" + f) failed
	-- a dica do botão da barra no idioma escolhido (o arquivo do pacote vem em português)
	try
	(
		local js = "{\"name\": \"Foliant\", \"tooltip\": \"" + (tx T 8 lang) + "\", \"icon\": \"Foliant_icon.png\", \"script\": \"Foliant/Foliant.ms\", \"order\": 30}"
		(dotNetClass "System.IO.File").WriteAllText (barDir + "tools\\Foliant.tool.json") js (dotNetObject "System.Text.UTF8Encoding" false)
	)
	catch ()
	copyIfMissing (src + "startup\\ArtificeStudioTools_startup.ms") ((getDir #userStartupScripts) + "\\ArtificeStudioTools_startup.ms") failed

	-- 4. ícones do macroScript (esquema de PNG por tamanho do Max 2017+, temas escuro e claro)
	local iconsOk = false
	try
	(
		local ui = getDir #userIcons
		for theme in #("Dark", "Light") do
		(
			local d = ui + "\\" + theme + "\\Foliant\\"
			makeDir d all:true
			for s in #(16, 24, 32, 48) do
				copyOver (src + "icons\\Foliant_" + (s as string) + ".png") (d + "Foliant_" + (s as string) + ".png") failed
		)
		iconsOk = true
	)
	catch ()

	-- 5. macroScripts (o Max grava o .mcr em usermacros sozinho)
	local run = "( on execute do fileIn ((getDir #userScripts) + \"\\\\Foliant\\\\Foliant.ms\") )"
	local ico = if iconsOk then " iconName:\"Foliant/Foliant\"" else ""
	-- o Max grava o .mcr em ANSI (página 1252): cirílico viraria "????", então no russo a dica do macro fica em inglês
	local ml = if lang == 4 then 1 else lang
	execute ("macroScript Foliant category:\"Artifice Studio Tools\" buttonText:\"Foliant\" tooltip:\"" + (tx T 8 ml) + "\"" + ico + " " + run)
	-- o macro antigo do Forest Hue passa a abrir o Foliant
	execute ("macroScript ForestHue category:\"Artifice Studio Tools\" buttonText:\"" + (tx T 10 ml) + "\" tooltip:\"" + (tx T 9 ml) + "\"" + ico + " " + run)
	try (colorMan.reInitIcons()) catch ()

	-- 6. recria a barra agora, sem precisar reabrir o Max
	local barOk = false
	local py = barDir + "artifice_toolbar.py"
	if (maxVersion())[1] >= 20000 and (doesFileExist py) do
		try (python.ExecuteFile py; barOk = true) catch ()

	if failed.count == 0 then
	(
		if ArtFH_InstallQuiet != true do
			messageBox ((tx T 1 lang) + (if barOk then (tx T 2 lang) else (tx T 3 lang)) + (tx T 4 lang) + (tx T 5 lang)) title:"Artifice Studio Tools"
	)
	else
	(
		local msg = tx T 6 lang
		for f in failed do msg += "• " + f + "\n"
		msg += tx T 7 lang
		messageBox msg title:"Artifice Studio Tools"
	)

)
