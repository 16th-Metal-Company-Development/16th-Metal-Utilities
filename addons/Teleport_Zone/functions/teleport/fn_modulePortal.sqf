/*
    Portal module function (persistent global, so it also runs for JIP clients).
    Each machine builds its own local trigger for this module, pairs it with the
    synced twin, then teleports entities LOCAL to this machine that enter it.

    Compact rewrite (2026-12-05). Same behaviour as the original except:
      - MET_portalBlockedID check removed (fn_triggerPortalTeleport no longer sets it)
      - overlap guard: entities also inside the twin's volume are skipped
      - MET_fnc_getPortalID no longer used (it only fed the blocked ID and a log line)
    Phase 2 will replace the per-module while loop with one shared CBA PFH.
*/
params [["_logic", objNull, [objNull]], ["_units", [], [[]]], ["_activated", true, [true]]];

if (isNull _logic || {!_activated}) exitWith { true };

// JIP re-runs the function; each machine only needs one trigger + monitor per module.
if (_logic getVariable ["MET_portalInitializedLocal", false]) exitWith { true };
_logic setVariable ["MET_portalInitializedLocal", true];

(_logic getVariable ["objectArea", [5, 2, getDir _logic, true, 5]]) params
[
    ["_sizeX", 5, [0]], ["_sizeY", 2, [0]], ["_angle", getDir _logic, [0]], ["_rectangle", true, [true]], ["_height", 5, [0]]
];

// Local trigger (last arg false = not broadcast) matching the Eden area.
private _portalTrigger = createTrigger ["EmptyDetector", getPosATL _logic, false];
_portalTrigger setPosASL (getPosASL _logic);
_portalTrigger setTriggerArea [_sizeX, _sizeY, _angle, _rectangle, _height];
_portalTrigger setTriggerActivation ["ANY", "PRESENT", true];
_portalTrigger setTriggerStatements ["this", "", ""];
_portalTrigger setTriggerInterval 0.02;   // fast, so aircraft can't skip a thin portal
_portalTrigger setVariable ["MET_portalModule", _logic];
_logic setVariable ["MET_portalTrigger", _portalTrigger];

private _portalClass = typeOf _logic;
private _fail =
{
    params ["_msg"];
    diag_log ("[MET Portals] " + _msg);
    if (hasInterface) then { systemChat ("MET Portal error: " + _msg) };
    deleteVehicle _portalTrigger;
    _logic setVariable ["MET_portalTrigger", objNull];
    true
};

// Modules init before Eden sync is resolved; wait for the mission to start.
waitUntil { uiSleep 0.05; time > 0 || {isNull _logic} };
if (isNull _logic) exitWith { deleteVehicle _portalTrigger; true };

// Find the synced twin: same class, not itself. _units is a fallback source.
private _linked  = [];
private _timeout = diag_tickTime + 10;
waitUntil
{
    uiSleep 0.1;
    private _all = _units + synchronizedObjects _logic;
    // x arrayIntersect x = x without duplicates (same trick as in the loop below).
    _linked = (_all arrayIntersect _all) select { !isNull _x && {_x != _logic} && {typeOf _x isEqualTo _portalClass} };
    _linked isNotEqualTo [] || {isNull _logic} || {diag_tickTime >= _timeout}
};
if (isNull _logic) exitWith { deleteVehicle _portalTrigger; true };
if (count _linked != 1) exitWith
{
    [format ["%1 expected one linked portal of class %2, found %3: %4", _logic, _portalClass, count _linked, _linked apply { typeOf _x }]] call _fail
};

// Wait for the twin to build its own trigger on this machine.
private _destinationModule = _linked # 0;
_timeout = diag_tickTime + 10;
waitUntil
{
    uiSleep 0.05;
    !isNull (_destinationModule getVariable ["MET_portalTrigger", objNull]) ||
    {isNull _logic} || {isNull _destinationModule} || {diag_tickTime >= _timeout}
};
if (isNull _logic || {isNull _destinationModule}) exitWith { deleteVehicle _portalTrigger; true };

private _destinationTrigger = _destinationModule getVariable ["MET_portalTrigger", objNull];
if (isNull _destinationTrigger) exitWith
{
    [format ["%1 timed out waiting for the trigger of %2", _logic, _destinationModule]] call _fail
};

diag_log format ["[MET Portals] Linked %1 to %2.", _logic, _destinationModule];

uiSleep 1;   // let the new trigger build its first detection list

// Every machine runs this, but only moves entities local to it
// (server AI, HC AI, each player's own unit/vehicle, Zeus-controlled units).
while { !isNull _logic && {!isNull _destinationModule} && {!isNull _portalTrigger} && {!isNull _destinationTrigger} } do
{
    private _detected = list _portalTrigger;
    if (!isNil "_detected") then
    {
        // vehicle _x = the unit on foot, or the vehicle it's in; arrayIntersect with
        // itself removes duplicates, so a full crew makes one call per vehicle.
        private _entities = _detected apply { vehicle _x };
        _entities = _entities arrayIntersect _entities;

        {
            if (
                local _x &&
                {_x inArea _portalTrigger} &&
                {!(_x inArea _destinationTrigger)}   // overlapping pair: never fire from the overlap
            ) then
            {
                [_x, _portalTrigger, _destinationTrigger] call MET_fnc_triggerPortalTeleport;
            };
        }
        forEach _entities;
    };
    uiSleep 0.02;
};

if (!isNull _portalTrigger) then { deleteVehicle _portalTrigger };
true
