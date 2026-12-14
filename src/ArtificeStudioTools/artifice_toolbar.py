# -*- coding: utf-8 -*-
"""Artifice Studio Tools: toolbar compartilhada dos scripts da Artifice no 3ds Max.

Cada ferramenta se registra com um arquivo  tools/<Nome>.tool.json  nesta pasta:
    {"name": "AeroCam", "tooltip": "...", "icon": "AeroCam_icon.png",
     "script": "AeroCam/AeroCam.ms", "order": 10}
"script" e relativo a pasta de scripts do usuario (getDir #userScripts).
Rodar este arquivo recria a toolbar inteira, sem duplicar botoes.
Funciona no 3ds Max 2018 ou mais novo (interface em Qt); compativel com Python 2 e 3.
"""
import glob
import io
import json
import os

from pymxs import runtime as rt

try:
    from PySide6 import QtCore, QtGui, QtWidgets
    QAction = QtGui.QAction
except ImportError:
    from PySide2 import QtCore, QtGui, QtWidgets
    QAction = QtWidgets.QAction

TOOLBAR_NAME = "ArtificeStudioTools"
TOOLBAR_TITLE = "Artifice Studio Tools"
HERE = os.path.dirname(os.path.abspath(__file__))


def _main_window():
    try:
        import qtmax
        return qtmax.GetQMaxMainWindow()
    except Exception:
        import MaxPlus
        return MaxPlus.GetQMaxMainWindow()


def _load_tools():
    tools = []
    for path in glob.glob(os.path.join(HERE, "tools", "*.tool.json")):
        try:
            with io.open(path, "r", encoding="utf-8-sig") as fh:
                tool = json.load(fh)
            if tool.get("name") and tool.get("script"):
                tools.append(tool)
        except Exception as exc:
            print("Artifice Studio Tools: nao li %s (%s)" % (path, exc))
    tools.sort(key=lambda t: (t.get("order", 100), t["name"].lower()))
    return tools


def _run(script):
    path = os.path.join(rt.getDir(rt.Name("userScripts")), script.replace("/", os.sep))
    if not os.path.isfile(path):
        # .ms (aberto) e .mse (fechado) sao equivalentes: usa o que estiver instalado
        base, ext = os.path.splitext(path)
        alt = base + (".mse" if ext.lower() == ".ms" else ".ms")
        if os.path.isfile(alt):
            path = alt
    if os.path.isfile(path):
        rt.fileIn(path)
    else:
        rt.messageBox("Arquivo nao encontrado:\n" + path, title=TOOLBAR_TITLE)


def _dock(mw, tb):
    """Encaixa a toolbar no fim da ultima linha de toolbars do topo (sem criar linha nova)."""
    top = QtCore.Qt.TopToolBarArea
    try:
        bars = [t for t in mw.findChildren(QtWidgets.QToolBar)
                if t is not tb and t.parentWidget() is mw and t.isVisible()
                and not t.isFloating() and mw.toolBarArea(t) == top]
        if not bars:
            raise RuntimeError("sem toolbars no topo")
        last_y = max(t.y() for t in bars)
        row = sorted([t for t in bars if abs(t.y() - last_y) < 4], key=lambda t: t.x())
        last = row[-1]
        mw.insertToolBar(last, tb)   # entra antes da ultima...
        mw.insertToolBar(tb, last)   # ...e a ultima volta para antes dela
    except Exception:
        mw.addToolBar(top, tb)


def build():
    mw = _main_window()
    was_floating = False
    for old in mw.findChildren(QtWidgets.QToolBar, TOOLBAR_NAME):
        was_floating = was_floating or old.isFloating()
        mw.removeToolBar(old)
        old.setParent(None)
        old.deleteLater()
    tools = _load_tools()
    if not tools:
        return None
    tb = QtWidgets.QToolBar(TOOLBAR_TITLE, mw)
    tb.setObjectName(TOOLBAR_NAME)
    tb.setIconSize(QtCore.QSize(24, 24))
    tb.setToolButtonStyle(QtCore.Qt.ToolButtonIconOnly)
    for tool in tools:
        icon_path = os.path.join(HERE, "tools", tool.get("icon", ""))
        if os.path.isfile(icon_path):
            act = QAction(QtGui.QIcon(icon_path), tool["name"], tb)
        else:
            act = QAction(tool["name"], tb)
        act.setToolTip(tool.get("tooltip", tool["name"]))
        act.triggered.connect(lambda checked=False, s=tool["script"]: _run(s))
        tb.addAction(act)
    _dock(mw, tb)
    tb.show()
    return tb


_tries = [0]


def _ready(mw):
    """A janela principal ja esta montada (toolbars do topo visiveis)?"""
    try:
        if not mw.isVisible():
            return False
        for t in mw.findChildren(QtWidgets.QToolBar):
            if t.objectName() != TOOLBAR_NAME and t.parentWidget() is mw and t.isVisible():
                return True
    except Exception:
        pass
    return False


def _ensure():
    """Na abertura do Max a interface ainda esta sendo montada quando os scripts de
    inicializacao rodam; espera ficar pronta e so entao cria a toolbar."""
    mw = _main_window()
    _tries[0] += 1
    if _ready(mw) or _tries[0] > 120:
        tb = build()
        # confere de novo um pouco depois: o Max pode restaurar o layout e esconder a toolbar
        QtCore.QTimer.singleShot(4000, _recheck)
    else:
        QtCore.QTimer.singleShot(500, _ensure)


def _recheck():
    mw = _main_window()
    bars = mw.findChildren(QtWidgets.QToolBar, TOOLBAR_NAME)
    if not bars or not bars[0].isVisible():
        build()


_ensure()
