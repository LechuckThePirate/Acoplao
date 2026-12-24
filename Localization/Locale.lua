local _, ns = ...

-- English text is the key: a missing translation shows the English one.
local es = {
    -- startup / slash command
    ["%d buttons in the dock. /acoplao opens the preferences."] = "%d botones en el dock. /acoplao abre las preferencias.",
    ["Usage: /acoplao [prefs|mode|style|minimap|lock|unlock|reset|scan|list|add <frame>|remove <frame>|version]"] =
        "Uso: /acoplao [prefs|mode|style|minimap|lock|unlock|reset|scan|list|add <frame>|remove <frame>|version]",
    ["%s is also gathering the minimap buttons. Disable one of the two."] =
        "%s también está recogiendo los botones del minimapa. Desactiva uno de los dos.",
    ["There is no button called %s."] = "No hay ningún botón llamado %s.",
    ["Styles: %s"] = "Estilos: %s",
    ["Open the icons (hold)"] = "Abrir los iconos (mantener)",
    ["on the minimap"] = "en el minimapa",
    ["in the dock"] = "en el dock",

    -- dock tooltip
    ["Drag an icon: change the order"] = "Arrastrar un icono: cambiar el orden",
    ["Drag it out of the bar: take it out"] = "Arrastrarlo fuera de la barra: quitarlo",
    ["Release to take it out"] = "Suelta para quitarlo",
    ["%s is out of the bar. The preferences can put it back: /acoplao"] =
        "%s ya no está en la barra. Puedes volver a ponerlo en las preferencias: /acoplao",
    ["Right-click: preferences"] = "Clic derecho: preferencias",

    -- minimap button
    ["Click: preferences"] = "Clic: preferencias",
    ["Drag: move"] = "Arrastrar: mover",

    ["Drag: move the bar to any edge"] = "Arrastrar: llevar la barra a cualquier borde",

    -- preferences window
    ["Mode: floating bar"] = "Modo: barra flotante",
    ["Mode: dockbar"] = "Modo: dockbar",
    ["Style"] = "Estilo",
    ["Bar"] = "Barra",
    ["Radial"] = "Radial",
    ["Fan"] = "Abanico",
    ["Chest"] = "Cofre",
    ["Minimap"] = "Minimapa",
    ["Portal"] = "Portal",
    ["Edge: top"] = "Borde: superior",
    ["Edge: right"] = "Borde: derecho",
    ["Edge: bottom"] = "Borde: inferior",
    ["Edge: left"] = "Borde: izquierdo",
    ["Icon on the minimap"] = "Icono en el minimapa",
    ["Floating addon icon"] = "Icono flotante del addon",
    ["Always in view (dockbar)"] = "Siempre visible (dockbar)",
    ["Show hidden"] = "Mostrar ocultos",
    ["Include Acoplao!!"] = "Incluir Acoplao!!",
    ["Hidden by its addon"] = "Oculto por su addon",
    ["Closing delay"] = "Tiempo hasta cerrarse",
    ["Buttons in the bar"] = "Botones en la barra",
    ["Icon size"] = "Tamaño de los iconos",
    ["Magnification"] = "Ampliación",
    ["Spacing"] = "Separación",
    ["Background opacity"] = "Opacidad del fondo",
    ["Mac-style square icons"] = "Iconos cuadrados estilo Mac",
    ["Sounds"] = "Sonidos",
    ["Bounce when clicked"] = "Rebotar al hacer clic",
    ["Lock position and order"] = "Bloquear posición y orden",
    ["Reset"] = "Restablecer",
    ["Close"] = "Cerrar",
}

local locale = GetLocale and GetLocale() or "enUS"
local active = (locale == "esES" or locale == "esMX") and es or {}

ns.L = setmetatable({}, { __index = function(_, key) return active[key] or key end })
ns.L_ES = es -- for the tests (every key used has a translation)
