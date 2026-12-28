//! Problems that testbenches of the xez fork ran into. Each design in
//! `tests/fixtures/xez/` checks itself and cites its LRM section.

use std::path::Path;
use xezim::{simulate, simulate_multi};

fn fixture(name: &str) -> String {
    let path = Path::new("tests/fixtures/xez").join(name);
    std::fs::read_to_string(&path).unwrap_or_else(|e| panic!("read {}: {e}", path.display()))
}

/// Every check printed `PASS`, and none is missing.
fn assert_checks(messages: &[String], want: usize) {
    let checks: Vec<&String> = messages
        .iter()
        .filter(|m| m.starts_with("PASS") || m.starts_with("FAIL"))
        .collect();
    assert!(checks.iter().all(|m| m.starts_with("PASS")), "{checks:#?}");
    assert_eq!(checks.len(), want, "{checks:#?}");
}

fn run(name: &str, want: usize) {
    let sim = simulate(&fixture(name), 1_000_000).expect("simulate");
    let messages: Vec<String> = sim.output.iter().map(|o| o.message.clone()).collect();
    assert_checks(&messages, want);
}

/// §3.14.3: package delays keep the package's precision in any module.
#[test]
fn package_delay_precision() {
    run("package_delay_precision.sv", 11);
}

/// §8.7, §25.9: `new` after a method that returned a virtual interface.
#[test]
fn virtual_interface_return_then_new() {
    run("virtual_interface_return_then_new.sv", 4);
}

/// §8.9, §8.25: `C#(T)::handle = new` from outside the class.
#[test]
fn new_into_static_specialization() {
    run("new_into_static_specialization.sv", 5);
}

/// §8.7, §7.8, §7.10: `element = new(handle)` in every kind of array.
#[test]
fn new_into_elements() {
    run("new_into_elements.sv", 6);
}

/// §10.7, §11.4.12, §23.9: properties named like functions of other classes.
#[test]
fn concat_into_properties() {
    run("concat_into_properties.sv", 2);
}

/// A UVM register model with front-door writes, reads, prediction and update.
#[test]
fn uvm_register_model() {
    let src = crate::uvm_integration_tests::uvm_dir().join("1.2/src");
    let package = std::fs::read_to_string(src.join("uvm_pkg.sv")).expect("read uvm_pkg.sv");
    let sim = simulate_multi(
        &[package, fixture("uvm_register_model.sv")],
        10_000,
        Some("top"),
        &[src.to_str().unwrap().to_string()],
        &[],
        None,
        false,
        None,
        None,
        &[("UVM_NO_DPI".to_string(), None)],
        &[],
        None,
        &[],
        0,
        u64::MAX,
        None,
        &[],
        None,
        None,
        None,
        None,
        false,
    )
    .expect("simulate");
    let messages: Vec<String> = sim.output.iter().map(|o| o.message.clone()).collect();
    assert_checks(&messages, 7);
}
