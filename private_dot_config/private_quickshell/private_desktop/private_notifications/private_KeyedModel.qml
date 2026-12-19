import Quickshell

// ScriptModel 0.3.2 mixes rows up when a list is rebuilt from new objects: a removal shifts the data into
// the neighbouring rows, and a row that moves up keeps its old data. So rows move with their old objects
// first, then each gets its new one.
ScriptModel {
    property var items: []

    objectProp: "key"
    onItemsChanged: {
        const old = new Map(values.map(item => [item[objectProp], item]));
        values = items.map(item => old.get(item[objectProp]) ?? item);
        values = items;
    }
}
