import QtQml
import Yasb
import Yasb.Common

QtObject {
    readonly property DataFolder dataFolder: DataFolder {}

    function file(name: string): string {
        return dataFolder.file(name)
    }

    function read(name: string): string {
        const p = dataFolder.file(name)
        return p ? FileStore.read(p) : ""
    }

    function write(name: string, text: string) {
        const p = dataFolder.file(name)
        if (p)
            FileStore.write(p, text)
    }
}
