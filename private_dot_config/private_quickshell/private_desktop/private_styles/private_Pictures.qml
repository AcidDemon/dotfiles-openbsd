import Quickshell
import Quickshell.Io
import qs.bar

// Has the pictures of all styles made for a theme and a screen size, and tells where they are; see pictures.qml.
Scope {
    id: root

    // "nord 5120x1440" to the pictures there are so far: name to { source, box }
    property var sets: ({})
    property var complete: []
    property var jobs: []
    // what the screens need now; anything else was only spun past
    required property var wanted

    // the pictures of `look` are made first; an urgent job takes the place of a running one, which goes on afterwards if
    // it is still wanted
    function request(set, look, urgent) {
        if (complete.includes(set) || maker.running && maker.set === set) return;
        const job = { set, look: look.join(" ") }, others = jobs.filter(other => other.set !== set && (!urgent || wanted.includes(other.set)));
        jobs = urgent ? [job].concat(others) : others.concat(job);
        if (!maker.running) next();
        else if (urgent) maker.running = false;
    }

    function next() {
        if (jobs.length === 0) return;
        const job = jobs[0];
        maker.set = job.set;
        maker.found = {};
        maker.exec([Tools.stylePictures, Quickshell.shellDir, Quickshell.stateDir, ...job.set.split(" "), job.look]);
    }

    Process {
        id: maker

        property string set
        property string folder
        property var found: ({})

        // a full set comes in one go
        function publish() {
            if (Object.keys(found).length === 0) return;
            root.sets = Object.assign({}, root.sets, { [set]: Object.assign({}, found) });
        }

        stdout: SplitParser {
            onRead: line => {
                const [name, value] = line.split(" ");
                if (name === "folder") {
                    maker.folder = line.slice(7);
                    return;
                }
                const [width, height, x, y] = value.split(/[x+]/).map(Number);
                maker.found[name] = { source: `file://${maker.folder}/${name}.png`, box: Qt.rect(x, y, width, height) };
                Qt.callLater(maker.publish);
            }
        }
        onExited: code => {
            publish();
            if (code === 0) root.complete = root.complete.concat(set);
            // one that was stopped for another waits behind it
            if (root.jobs[0]?.set === set) root.jobs = root.jobs.slice(1);
            root.next();
        }
    }
}
