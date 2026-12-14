-- Artifice Studio Tools: rebuilds the brand toolbar every time 3ds Max starts
(
	local f = (getDir #userScripts) + "\\ArtificeStudioTools\\artifice_toolbar.py"
	if (maxVersion())[1] >= 20000 and (doesFileExist f) do
	(
		try (python.ExecuteFile f)
		catch (format "Artifice Studio Tools: could not create the toolbar (%).\n" (getCurrentException()))
	)
)
