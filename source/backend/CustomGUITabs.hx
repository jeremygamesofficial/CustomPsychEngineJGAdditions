package backend;

import flixel.FlxG;

#if (MODS_ALLOWED && sys)
import sys.FileSystem;
import sys.io.File;
#end

class CustomGUITabs
{
	static var tabsByMod:Map<String, Array<Dynamic>> = new Map<String, Array<Dynamic>>();

	static function normalizedName(value:String):String
	{
		return value == null ? '' : StringTools.trim(value).toLowerCase();
	}

	static function sameName(first:String, second:String):Bool
	{
		return normalizedName(first) == normalizedName(second);
	}

	public static function getAll():Array<Dynamic>
	{
		#if (MODS_ALLOWED && sys)
		var mod:String = Mods.currentModDirectory;
		if(mod != null && mod.length > 0)
		{
			if(tabsByMod.exists(mod))
				return tabsByMod.get(mod);

			var file:String = tabsFile(mod);
			var tabs:Array<Dynamic> = readTabsFile(file);
			if(tabs == null)
			{
				// The writer retains a .bak copy. Recover it when the main JSON is
				// missing, truncated, or has an invalid root/schema.
				tabs = readTabsFile(file + '.bak');
				if(tabs != null)
				{
					trace('Recovered custom GUI screens from backup ' + file + '.bak');
					try
					{
						File.copy(file + '.bak', file);
					}
					catch(error:Dynamic)
					{
						trace('Could not restore custom GUI tabs file from backup: ' + Std.string(error));
					}
				}
			}
			if(tabs == null) tabs = [];
			tabs = sanitizeTabs(tabs);
			tabsByMod.set(mod, tabs);
			return tabs;
		}
		#end

		var tabs:Dynamic = FlxG.save == null || FlxG.save.data == null ? null : FlxG.save.data.customGUITabs;
		if(tabs == null || !Std.isOfType(tabs, Array)) return [];
		var clean:Array<Dynamic> = sanitizeTabs(cast tabs);
		FlxG.save.data.customGUITabs = clean;
		return clean;
	}

	static function sanitizeTabs(source:Array<Dynamic>):Array<Dynamic>
	{
		var clean:Array<Dynamic> = [];
		var seenTabs:Map<String, Bool> = new Map<String, Bool>();
		if(source == null) return clean;
		for(tab in source)
		{
			// Saved JSON is user-editable. Ignore primitive / malformed rows before
			// using Reflect.field or exposing them to the menu and preview states.
			if(tab == null || Type.typeof(tab) != TObject) continue;
			var rawName:Dynamic = Reflect.field(tab, 'name');
			if(rawName == null) continue;
			var name:String = StringTools.trim(Std.string(rawName));
			var tabKey:String = normalizedName(name);
			if(name.length == 0 || seenTabs.exists(tabKey)) continue;
			seenTabs.set(tabKey, true);
			Reflect.setField(tab, 'name', name);

			var rawElements:Dynamic = Reflect.field(tab, 'elements');
			var elements:Array<Dynamic> = [];
			var seenElements:Map<String, Bool> = new Map<String, Bool>();
			if(Std.isOfType(rawElements, Array))
			{
				var sourceElements:Array<Dynamic> = cast rawElements;
				for(item in sourceElements)
				{
					if(item == null || Type.typeof(item) != TObject) continue;
					var rawElementName:Dynamic = Reflect.field(item, 'name');
					var rawType:Dynamic = Reflect.field(item, 'type');
					var rawValue:Dynamic = Reflect.field(item, 'value');
					if(rawElementName == null || rawType == null) continue;
					var elementName:String = StringTools.trim(Std.string(rawElementName));
					var elementKey:String = normalizedName(elementName);
					var elementType:String = StringTools.trim(Std.string(rawType)).toLowerCase();
					if(elementName.length == 0 || seenElements.exists(elementKey)) continue;
					if(elementType != 'text' && elementType != 'image' && elementType != 'animated'
						&& elementType != 'icon' && elementType != 'rectangle') continue;
					seenElements.set(elementKey, true);
					Reflect.setField(item, 'name', elementName);
					Reflect.setField(item, 'type', elementType);
					Reflect.setField(item, 'value', rawValue == null ? '' : Std.string(rawValue));
					elements.push(item);
				}
			}
			Reflect.setField(tab, 'elements', elements);
			// Legacy screen-level text is optional. Normalize malformed JSON values
			// to text so preview / menu construction never calls .length on an object.
			var rawTabText:Dynamic = Reflect.field(tab, 'text');
			Reflect.setField(tab, 'text', rawTabText == null ? '' : Std.string(rawTabText));
			clean.push(tab);
		}
		return clean;
	}

	public static function find(name:String):Dynamic
	{
		for(tab in getAll())
		{
			if(tab != null && sameName(Std.string(tab.name), name))
				return tab;
		}
		return null;
	}

	public static function saveTab(name:String):Void
	{
		name = StringTools.trim(name);
		if(name.length == 0) throw 'GUI screen name cannot be empty.';
		var tabs:Array<Dynamic> = getAll();
		// Work on a new array. getAll() returns the live per-mod cache, so mutating
		// it before the file commit would make a failed save appear successful in memory.
		var updatedTabs:Array<Dynamic> = tabs.copy();
		var tab:Dynamic = find(name);
		if(tab == null)
		{
			tab = {name: name, elements: []};
			updatedTabs.push(tab);
		}

		saveAll(updatedTabs);
	}

	public static function saveElement(tabName:String, elementName:String, type:String, value:String, previousElementName:String = null):Void
	{
		tabName = StringTools.trim(tabName);
		elementName = StringTools.trim(elementName);
		if(tabName.length == 0 || elementName.length == 0) throw 'GUI screen and element names are required.';
		if(type != 'text' && type != 'image' && type != 'animated' && type != 'icon' && type != 'rectangle') throw 'Unsupported GUI element type: ' + type;
		if(value == null) value = '';
		var tabs:Array<Dynamic> = getAll();
		var tabIndex:Int = -1;
		for(i in 0...tabs.length)
			if(tabs[i] != null && sameName(Std.string(tabs[i].name), tabName)) { tabIndex = i; break; }
		if(tabIndex < 0)
			throw 'The GUI screen no longer exists. Refresh the screen library and try again.';

		var originalTab:Dynamic = tabs[tabIndex];
		var originalElements:Array<Dynamic> = originalTab.elements == null ? [] : cast originalTab.elements;
		var elements:Array<Dynamic> = originalElements.copy();
		var elementIndex:Int = -1;
		if(previousElementName != null && StringTools.trim(previousElementName).length > 0)
		{
			// An edit must resolve to the exact selected row. If it disappeared,
			// don't silently turn an edit into a create operation.
			for(i in 0...elements.length)
			{
				var item:Dynamic = elements[i];
				if(item != null && sameName(Std.string(item.name), previousElementName)) { elementIndex = i; break; }
			}
			if(elementIndex < 0)
				throw 'The selected GUI element no longer exists. Refresh the screen list and try again.';
			for(i in 0...elements.length)
			{
				var item:Dynamic = elements[i];
				if(item != null && i != elementIndex && sameName(Std.string(item.name), elementName))
					throw 'An element named "' + elementName + '" already exists on this screen.';
			}
		}
		else
		{
			// Adding a new row must never overwrite a different row with the same
			// key. This also protects callers outside the visible workspace UI.
			for(item in elements)
			{
				if(item != null && sameName(Std.string(item.name), elementName))
					throw 'An element named "' + elementName + '" already exists on this screen.';
			}
		}

		if(elementIndex < 0)
			elements.push({name: elementName, type: type, value: value});
		else
		{
			// Clone the object as well as the array so the original cached screen
			// remains untouched until saveAll has committed successfully.
			var updatedElement:Dynamic = Reflect.copy(elements[elementIndex]);
			Reflect.setField(updatedElement, 'name', elementName);
			Reflect.setField(updatedElement, 'type', type);
			Reflect.setField(updatedElement, 'value', value);
			elements[elementIndex] = updatedElement;
		}
		var updatedTab:Dynamic = Reflect.copy(originalTab);
		Reflect.setField(updatedTab, 'elements', elements);
		var updatedTabs:Array<Dynamic> = tabs.copy();
		updatedTabs[tabIndex] = updatedTab;
		saveAll(updatedTabs);
	}

	public static function deleteTab(name:String):Bool
	{
		var tabs:Array<Dynamic> = getAll();
		var updatedTabs:Array<Dynamic> = tabs.copy();
		for(i in 0...updatedTabs.length)
		{
			if(updatedTabs[i] != null && sameName(Std.string(updatedTabs[i].name), name))
			{
				updatedTabs.splice(i, 1);
				saveAll(updatedTabs);
				return true;
			}
		}
		return false;
	}

	public static function deleteElement(tabName:String, elementName:String):Bool
	{
		var tabs:Array<Dynamic> = getAll();
		var tabIndex:Int = -1;
		for(i in 0...tabs.length)
			if(tabs[i] != null && sameName(Std.string(tabs[i].name), tabName)) { tabIndex = i; break; }
		if(tabIndex < 0 || tabs[tabIndex].elements == null) return false;
		var originalTab:Dynamic = tabs[tabIndex];
		var elements:Array<Dynamic> = (cast originalTab.elements:Array<Dynamic>).copy();
		for(i in 0...elements.length)
		{
			if(elements[i] != null && sameName(Std.string(elements[i].name), elementName))
			{
				elements.splice(i, 1);
				var updatedTab:Dynamic = Reflect.copy(originalTab);
				Reflect.setField(updatedTab, 'elements', elements);
				var updatedTabs:Array<Dynamic> = tabs.copy();
				updatedTabs[tabIndex] = updatedTab;
				saveAll(updatedTabs);
				return true;
			}
		}
		return false;
	}

	static function saveAll(tabs:Array<Dynamic>):Void
	{
		#if (MODS_ALLOWED && sys)
		var mod:String = Mods.currentModDirectory;
		if(mod != null && mod.length > 0)
		{
			var file:String = tabsFile(mod);
			ensureDirectory(file.substring(0, file.lastIndexOf('/')));
			var temporary:String = file + '.tmp';
			File.saveContent(temporary, haxe.Json.stringify({tabs: tabs}, null, '\t'));
			commitTemporaryFile(file, temporary);
			tabsByMod.set(mod, tabs);
			return;
		}
		#end
		if(FlxG.save == null || FlxG.save.data == null)
			throw 'Game preferences are not available to save custom GUI screens.';
		var previous:Dynamic = FlxG.save.data.customGUITabs;
		FlxG.save.data.customGUITabs = tabs;
		try
		{
			if(!FlxG.save.flush()) throw 'The game save did not confirm writing custom GUI screens.';
		}
		catch(error:Dynamic)
		{
			// Keep the in-memory prefs in sync with disk if the flush fails.
			FlxG.save.data.customGUITabs = previous;
			throw error;
		}
	}

	#if (MODS_ALLOWED && sys)
	static function readTabsFile(file:String):Array<Dynamic>
	{
		if(!FileSystem.exists(file)) return null;
		try
		{
			var data:Dynamic = haxe.Json.parse(File.getContent(file));
			if(data != null && Type.typeof(data) == TObject && Std.isOfType(Reflect.field(data, 'tabs'), Array))
			{
				var tabs:Array<Dynamic> = cast Reflect.field(data, 'tabs');
				if(tabs.length == 0) return tabs;
				var validTabs:Int = 0;
				for(tab in tabs)
				{
					if(tab == null || Type.typeof(tab) != TObject) continue;
					var name:Dynamic = Reflect.field(tab, 'name');
					if(name == null || StringTools.trim(Std.string(name)).length == 0) continue;
					var elements:Dynamic = Reflect.field(tab, 'elements');
					if(elements != null && !Std.isOfType(elements, Array)) continue;
					validTabs++;
				}
				if(validTabs > 0) return tabs;
				trace('Custom GUI tabs file contains no valid screen records: ' + file);
			}
			else
				trace('Custom GUI tabs file has an invalid root/schema: ' + file);
		}
		catch(error:Dynamic)
		{
			trace('Failed to parse custom GUI tabs $file: ' + Std.string(error));
		}
		return null;
	}

	static function tabsFile(mod:String):String
	{
		return Paths.mods(mod + '/data/gui/tabs.json');
	}

	static function ensureDirectory(path:String):Void
	{
		var current:String = '';
		for(part in path.split('/'))
		{
			if(part.length == 0)
				continue;
			current = current.length == 0 ? part : current + '/' + part;
			if(!FileSystem.exists(current))
				FileSystem.createDirectory(current);
		}
	}

	/** Replace a mod data file while retaining/restoring the previous version if rename fails. */
	static function commitTemporaryFile(file:String, temporary:String):Void
	{
		var backup:String = file + '.bak';
		var hadOriginal:Bool = FileSystem.exists(file);
		try
		{
			if(hadOriginal) File.copy(file, backup);
			if(hadOriginal) FileSystem.deleteFile(file);
			FileSystem.rename(temporary, file);
		}
		catch(error:Dynamic)
		{
			if(hadOriginal && !FileSystem.exists(file) && FileSystem.exists(backup))
			{
				try
				{
					File.copy(backup, file);
				}
				catch(restoreError:Dynamic)
				{
					trace('Failed to restore GUI tabs backup $backup: ' + Std.string(restoreError));
				}
			}
			if(FileSystem.exists(temporary))
			{
				try
				{
					FileSystem.deleteFile(temporary);
				}
				catch(cleanupError:Dynamic) {}
			}
			throw error;
		}
	}
	#end
}
