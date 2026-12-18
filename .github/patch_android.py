import os, re

# 1) INTERNET permission + app label
mp = 'android/app/src/main/AndroidManifest.xml'
s = open(mp, encoding='utf-8').read()
if 'android.permission.INTERNET' not in s:
    s = s.replace('<application', '<uses-permission android:name="android.permission.INTERNET"/>\n    <application', 1)
s = re.sub(r'android:label="[^"]*"', 'android:label="Ludo"', s, count=1)
open(mp, 'w', encoding='utf-8').write(s)

# 2) fixed signing config (same SHA-1 on every build)
kts = 'android/app/build.gradle.kts'
groovy = 'android/app/build.gradle'

if os.path.exists(kts):
    g = open(kts, encoding='utf-8').read()
    block = '''    signingConfigs {
        create("ludo") {
            val props = Properties()
            val f = rootProject.file("key.properties")
            if (f.exists()) props.load(FileInputStream(f))
            keyAlias = props["keyAlias"] as String?
            keyPassword = props["keyPassword"] as String?
            storeFile = (props["storeFile"] as String?)?.let { file(it) }
            storePassword = props["storePassword"] as String?
        }
    }

'''
    g = g.replace('    buildTypes {', block + '    buildTypes {', 1)
    if 'import java.util.Properties' not in g:
        g = 'import java.io.FileInputStream\nimport java.util.Properties\n\n' + g
    g = g.replace('signingConfigs.getByName("debug")', 'signingConfigs.getByName("ludo")')
    open(kts, 'w', encoding='utf-8').write(g)
elif os.path.exists(groovy):
    g = open(groovy, encoding='utf-8').read()
    block = '''    signingConfigs {
        ludo {
            def props = new Properties()
            def f = rootProject.file("key.properties")
            if (f.exists()) props.load(new FileInputStream(f))
            keyAlias props['keyAlias']
            keyPassword props['keyPassword']
            storeFile props['storeFile'] ? file(props['storeFile']) : null
            storePassword props['storePassword']
        }
    }

'''
    g = g.replace('    buildTypes {', block + '    buildTypes {', 1)
    g = g.replace('signingConfigs.debug', 'signingConfigs.ludo')
    open(groovy, 'w', encoding='utf-8').write(g)
else:
    raise SystemExit('build.gradle not found')
print('patched')
