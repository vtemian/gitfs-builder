//! Generate Debian copyright stanzas from Cargo metadata and the shipped license texts.
use std::{
    collections::BTreeMap,
    fs, io,
    path::{Path, PathBuf},
};

fn license_texts(dir: &Path, root: &Path, texts: &mut BTreeMap<PathBuf, String>) -> io::Result<()> {
    for entry in fs::read_dir(dir)? {
        let entry = entry?;
        let path = entry.path();
        let kind = entry.file_type()?;
        if kind.is_dir() {
            license_texts(&path, root, texts)?;
        } else if kind.is_file() {
            let name = entry.file_name().to_string_lossy().to_ascii_uppercase();
            let stem = name.split(['.', '-', '_']).next().unwrap();
            if matches!(
                stem,
                "LICENSE" | "LICENCE" | "COPYING" | "COPYRIGHT" | "NOTICE" | "UNLICENSE"
            ) && !name.ends_with(".RS")
            {
                let text = fs::read_to_string(&path)?;
                if !text.trim().is_empty() {
                    texts.insert(path.strip_prefix(root).unwrap().to_owned(), text);
                }
            }
        }
    }
    Ok(())
}

fn main() -> io::Result<()> {
    let mut crates = BTreeMap::new();
    for line in io::stdin().lines() {
        let line = line?;
        let fields: Vec<_> = line.split('\t').collect();
        let [name, authors, license] = fields.as_slice() else {
            panic!("invalid Cargo metadata row");
        };
        crates.insert(name.to_string(), (authors.to_string(), license.to_string()));
    }
    assert!(!crates.is_empty(), "empty Cargo metadata");
    for entry in fs::read_dir("vendor")? {
        let name = entry?.file_name().into_string().unwrap();
        assert!(crates.contains_key(&name), "missing metadata for {name}");
    }
    for (name, (authors, license)) in crates {
        let root = Path::new("vendor").join(&name);
        let mut texts = BTreeMap::new();
        license_texts(&root, &root, &mut texts)?;
        let holder = if authors.is_empty() {
            format!("{name} contributors")
        } else {
            authors
        };
        let license = license
            .replace('/', " or ")
            .replace(" OR ", " or ")
            .replace(" AND ", " and ");
        println!("\nFiles: vendor/{name}/*\nCopyright: {holder}\nLicense: {license}");
        if !texts.keys().any(|p| p.components().count() == 1) {
            assert!(
                license.split_whitespace().any(|s| s == "Apache-2.0"),
                "{name} has no top-level license text. Review its license before packaging."
            );
            println!(" See /usr/share/common-licenses/Apache-2.0");
        }
        for (path, text) in texts {
            println!(" .\n {}", path.display());
            for line in text.lines() {
                let line = line.trim_end();
                println!(" {}", if line.is_empty() { "." } else { line });
            }
        }
    }
    Ok(())
}
