package;

import haxe.Json;
import sys.FileSystem;
import sys.io.File;

typedef Library = {
	name:String, type:String,
	version:String, dir:String,
	ref:String, url:String
}

class Main {
	public static function main():Void {
		// Create a folder to prevent messing with hmm libraries
		if (!FileSystem.exists(".haxelib"))
			FileSystem.createDirectory(".haxelib");

		// brief explanation: first we parse a json containing the library names, data, and such
		final libs:Array<Library> = Json.parse(File.getContent('./hmm.json')).dependencies;

		// now we loop through the data we currently have
		var failed:Bool = false;
		for (data in libs) {
			var args:Array<String> = ["--quiet"];
			switch (data.type) {
				case "install", "haxelib": // for libraries only available in the haxe package manager
					args.push("install");
					args.push(data.name);
					if (data.version != null && data.version.length > 0)
						args.push(data.version);
				case "git":
					args.push("git");
					args.push(data.name);
					args.push(data.url);
					var ref:String = data.ref == null ? "" : data.ref;
					if (ref.length > 0)
						args.push(ref);
				default: // and finally, throw an error if the library has no type
					Sys.println('[PSYCH ENGINE SETUP]: Unable to resolve library of type "${data.type}" for library "${data.name}"');
					failed = true;
					continue;
			}

			try {
				var exitCode:Int = Sys.command("haxelib", args);
				if (exitCode != 0) {
					Sys.println('[PSYCH ENGINE SETUP]: Failed to install "${data.name}" (haxelib exited with code $exitCode).');
					failed = true;
				}
			} catch (error:Dynamic) {
				Sys.println('[PSYCH ENGINE SETUP]: Failed to run haxelib for "${data.name}": ${Std.string(error)}');
				failed = true;
			}
		}

		Sys.exit(failed ? 1 : 0);
	}
}
