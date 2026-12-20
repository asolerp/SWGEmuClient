// Copyright Epic Games, Inc. All Rights Reserved.

using UnrealBuildTool;

public class SWGDevToolset : ModuleRules
{
	public SWGDevToolset(ReadOnlyTargetRules Target) : base(Target)
	{
		// Keep file-local helpers isolated when UBT groups C++ sources.
		bUseUnity = false;
		PCHUsage = ModuleRules.PCHUsageMode.UseExplicitOrSharedPCHs;

		PublicDependencyModuleNames.AddRange(
			new string[]
			{
				"Core",
			}
		);

		PrivateDependencyModuleNames.AddRange(
			new string[]
			{
				"CoreUObject",
				"Engine",
				"InputCore",
				"SWGEmuClient",
				"SWGTre",
				"ToolsetRegistry",
				"UnrealEd",
				"MaterialEditor",
				"RenderCore",
				"RHI",
				"AssetTools",
				"AssetRegistry",
			}
		);

		if (Target.Platform == UnrealTargetPlatform.Win64)
		{
			PrivateDependencyModuleNames.Add("LiveCoding");
		}
	}
}
