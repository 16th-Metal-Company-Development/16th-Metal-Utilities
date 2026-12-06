/*
    Teleports one LOCAL entity from portal trigger _source to its twin _destination.
    Called by fn_modulePortal's monitor loop for each local entity inside _source.

    Compact rewrite (2026-12-05). Same behaviour as the original except:
      - filter (logics, cameras) and size check added
      - exits just OUTSIDE the destination face instead of mirrored depth inside it
      - MET_portalBlockedID + release monitor removed: landing outside the destination
        volume means its trigger can't see you, so there is nothing to block
*/
params [["_entity", objNull, [objNull]], ["_source", objNull, [objNull]], ["_destination", objNull, [objNull]]];

if (
    isNull _entity ||
    {isNull _source} ||
    {isNull _destination} ||
    {_entity isKindOf "Logic"} ||
    {typeOf _entity == "camera"} ||
    {_source isEqualTo _destination} ||
    {!local _entity} ||
    {_entity getVariable ["MET_portalTeleportPending", false]} ||
    {
        // TRUE = too big for the portal face. Infantry exempt (pose-inflated boxes).
        !(_entity isKindOf "CAManBase") &&
        {
            (boundingBoxReal _entity) params ["_bbMin", "_bbMax"];
            private _size = _bbMax vectorDiff _bbMin;                       // [width, length, height]
            (triggerArea _source) params ["_halfW", "", "_angle", "", "_halfH"];  // "" skips an element
            private _rel    = (getDir _entity) - _angle;
            private _across = abs ((_size # 0) * cos _rel) + abs ((_size # 1) * sin _rel);
            (_across - 0.25 > 2 * _halfW) || {_halfH > 0 && {(_size # 2) - 0.25 > 2 * _halfH}}
        }
    }
) exitWith { false };

_entity setVariable ["MET_portalTeleportPending", true];

[_entity, _source, _destination] spawn
{
    params ["_entity", "_source", "_destination"];

    private _module = _source getVariable ["MET_portalModule", objNull];
    if (isNull _module || {isNull (_destination getVariable ["MET_portalModule", objNull])}) exitWith
    {
        _entity setVariable ["MET_portalTeleportPending", false];
    };

    // Source portal settings. Eden attributes can arrive as strings, so coerce.
    private _fade   = _module getVariable ["FadeOut", false];
    private _time   = _module getVariable ["FadeTime", 0];
    private _sound  = _module getVariable ["SoundPath", ""];
    private _freeze = _module getVariable ["FreezeOnTransit", true];
    if !(_fade   isEqualType true) then { _fade   = parseNumber str _fade > 0 };
    if !(_freeze isEqualType true) then { _freeze = parseNumber str _freeze > 0 };
    if !(_time   isEqualType 0)    then { _time   = parseNumber str _time };
    if !(_sound  isEqualType "")   then { _sound  = str _sound };

    private _useFade   = _fade && {_time > 0};
    private _useFreeze = _useFade && {_freeze};

    // Human players riding along, incl. Zeus remote-controlling AI.
    // [a, b] select bool picks b when true.
    private _players = [];
    {
        private _p = [remoteControlled _x, _x] select (isPlayer _x);
        if (!isNull _p) then { _players pushBackUnique _p };
    }
    forEach ([[_entity], crew _entity] select !(_entity isKindOf "Man"));

    // remoteExecCall to a player object runs on that player's machine, including
    // this one when the player is local, so no local/remote branch is needed.
    private _transition =
    {
        params ["_mode", "_snd"];
        if (_players isNotEqualTo []) then
        {
            [_mode, _time, _snd] remoteExecCall ["MET_fnc_portalClientTransition", _players];
        };
    };

    // Entry state. With freeze it's what we teleport; without, we re-read after the fade.
    private _captureState = { [getPosASL _entity, vectorDir _entity, vectorUp _entity, velocity _entity] };
    private _state = call _captureState;

    // Which face it came in through, decided at ENTRY so walking during an unfrozen
    // fade can't flip it. +1 = the source's forward (+f) face.
    private _srcDir    = (triggerArea _source) # 2;
    private _srcF      = [sin _srcDir, cos _srcDir, 0];
    private _entrySide = [-1, 1] select ((((_state # 0) vectorDiff getPosASL _source) vectorDotProduct _srcF) >= 0);

    private _simWasOn = simulationEnabled _entity;
    if (_useFreeze) then
    {
        _entity setVelocity [0, 0, 0];
        if (_simWasOn) then { _entity enableSimulationGlobal false };
    };

    if (_useFade) then { ["OUT", _sound] call _transition; sleep _time };

    if (_useFreeze && {_simWasOn} && {!isNull _entity}) then { _entity enableSimulationGlobal true };

    if (!isNull _entity && {!isNull _source} && {!isNull _destination} && {local _entity}) then
    {
        if (!_useFreeze) then { _state = call _captureState };
        _state params ["_pos", "_vDir", "_vUp", "_vel"];

        // Lateral is measured on the source's LEFT so it mirrors, as in the original.
        private _dstDir   = (triggerArea _destination) # 2;
        private _srcLeft  = [-cos _srcDir, sin _srcDir, 0];
        private _dstF     = [sin _dstDir, cos _dstDir, 0];
        private _dstRight = [cos _dstDir, -sin _dstDir, 0];

        private _rel     = _pos vectorDiff getPosASL _source;
        private _lateral = _rel vectorDotProduct _srcLeft;

        // Just outside the destination face on the entry side (was: mirrored depth,
        // which landed you inside the volume).
        private _exitDepth = _entrySide * (((triggerArea _destination) # 1) + 0.05);

        private _newPos = (getPosASL _destination)
            vectorAdd (_dstRight vectorMultiply _lateral)
            vectorAdd (_dstF vectorMultiply _exitDepth)
            vectorAdd [0, 0, _rel # 2];

        // Rotate dir, up and velocity about Z by the portal-to-portal turn.
        private _turn = _dstDir - _srcDir + 180;
        private _rotZ =
        {
            params ["_v"];
            [(_v # 0) * cos _turn + (_v # 1) * sin _turn, (_v # 1) * cos _turn - (_v # 0) * sin _turn, _v # 2]
        };

        _entity setVelocity [0, 0, 0];
        _entity setPosASL _newPos;
        _entity setVectorDirAndUp [[_vDir] call _rotZ, [_vUp] call _rotZ];
        _entity setVelocity ([_vel] call _rotZ);
    };

    if (_useFade) then { ["IN", ""] call _transition; sleep _time };

    _entity setVariable ["MET_portalTeleportPending", false];
};

true
