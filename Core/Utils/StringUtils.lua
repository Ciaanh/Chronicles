local FOLDER_NAME, private = ...

--[[
=================================================================================
Module: StringUtils
Purpose: String manipulation and text processing utilities
Dependencies: None (core utility module)
Author: Chronicles Team
=================================================================================

This module provides string utilities including:
- HTML content detection
- Uppercasing that covers accented Latin letters

Usage Example:
    if StringUtils.ContainsHTML(page) then ... end
=================================================================================
]]

private.Core.Utils = private.Core.Utils or {}
private.Core.Utils.StringUtils = {}

local StringUtils = private.Core.Utils.StringUtils

--[[
    Check if text contains HTML markup
    @param text [any] Value to check; non-strings are reported as non-HTML rather than raising,
                      because page content can come from plugin-supplied data
    @return [boolean] True if text contains HTML
]]
function StringUtils.ContainsHTML(text)
    return type(text) == "string" and string.lower(text):find("<html>") ~= nil
end

--[[
    Uppercase a UTF-8 string, accented Latin letters included

    string.upper only knows ASCII, which leaves "année" as "ANNéE". The Latin-1 lowercase letters (à to
    þ) are the two bytes C3 A0 to C3 BE, their capitals 20 lower; C3 B7 is the division sign. œ is the
    only other letter French needs.

    @param text [string]
    @return [string]
]]
function StringUtils.Upper(text)
    local upper = string.upper(text)
    upper = string.gsub(
        upper,
        "\195([\160-\190])",
        function(char)
            local byte = string.byte(char)
            if byte == 183 then
                return nil
            end
            return "\195" .. string.char(byte - 32)
        end
    )
    upper = string.gsub(upper, "\197\147", "\197\146")
    return upper
end
