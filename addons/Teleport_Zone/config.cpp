class CfgPatches
{
	class MET_Teleport_Zone
	{
		units[] = { "MET_Module_Teleport"};
		requiredVersion = 1.0;
		requiredAddons[] = { "A3_Modules_F" };
	};
};


class CfgFactionClasses
{
	class NO_CATEGORY;
	class MET_Category_Modules : NO_CATEGORY
	{
		displayName = "[16th] Modules";
	};
};

class CfgVehicles
{
	class Logic;
	class Module_F : Logic
	{
		class AttributesBase
		{
			class Default;
			class Edit;
			class Combo;
			class Checkbox;
			class CheckboxNumber;
			class ModuleDescription;
			class Units;
		};

		class ModuleDescription
		{
			class AnyBrain;
		};
	};

	class MET_Module_Teleport : Module_F
	{
		scope = 2;
		scopeCurator = 0;

		displayName = "[16th] Portal";
		category = "MET_Category_Modules";	

		function = "MET_fnc_modulePortal";
		functionPriority = 1;

		isGlobal = 2;
		isTriggerActivated = 0;
		isDisposable = 0;
		is3DEN = 0;

		curatorCanAttach = 0;

		canSetArea = 1;
		canSetAreaShape = 1;
		canSetAreaHeight = 1;

		class AttributeValues
		{
			size3[] = { 5, 2, 5 };
			isRectangle = 1;
		};

		class Attributes : AttributesBase
		{
			class FadeOut : Checkbox
			{
				property = "MET_ModulePortal_F_FadeOut";
				displayName = "Fade Out";
				tooltip = "Fade affected players before teleporting.";
				typeName = "BOOL";
				defaultValue = "false";
			};

			class FreezeOnTransit : Checkbox
			{
				property = "MET_ModulePortal_F_FreezeOnTransit";
				displayName = "Freeze on Transit";
				tooltip = "Prevents the affected unit or vehicle from moving during the fade-out transition.";
				typeName = "BOOL";
				defaultValue = "true";
			};

			class FadeTime : Edit
			{
				property = "MET_ModulePortal_F_FadeTime";
				displayName = "Fade Time";
				tooltip = "Fade duration in seconds.";
				typeName = "NUMBER";
				defaultValue = "1";
			};

			class SoundPath : Edit
			{
				property = "MET_ModulePortal_F_SoundPath";
				displayName = "Transition Sound";
				tooltip = "Optional CfgSounds class or sound-file path.";
				typeName = "STRING";
				defaultValue = "''";
			};

			class ModuleDescription : ModuleDescription {};
		};

		class ModuleDescription : ModuleDescription
		{
			description =
				"Defines one end of a portal. Synchronize exactly two Linked Portal modules together. The module direction points away from the portal surface and into the playable area.";

			sync[] =
			{
				"MET_ModulePortal_F"
			};
		};
	};
};

class CfgFunctions
{
	class MET
	{
		tag = "MET"; 

		class Portals
		{
			file = "z\MET\addons\teleport_zone\functions\teleport";

			class getPortalID {};
			class modulePortal {};
			class portalClientTransition {};
			class triggerPortalTeleport {};
		};
	};
};