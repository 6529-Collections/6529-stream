"""Verify the r14 creator release and network Safe forwarding from public Sepolia receipts.

Usage: python script/sepolia/verify_primary_share_withdrawals.py --record deployments/11155111/core-1798592364.json --flow deployments/11155111/flows/r14.json --preflight deployments/11155111/flows/r14-payout-preflight.json --paid-outcomes deployments/11155111/flows/r14-paid-outcomes.json --rpc PUBLIC_SEPOLIA_RPC --out deployments/11155111/flows/r14-withdrawals.json
Reads historical state and recorded transactions only; no keys, signing, or transactions.
"""

import argparse
import json
import subprocess
import sys
from pathlib import Path

import verify_primary_share_receipts as paid


REPO_ROOT = Path(__file__).resolve().parents[2]
NETWORK_SAFE = "0x54a769fe591c3f47cf83d30b69e576497ce34454"
RELEASE = "0x31216eb8"
FORWARD = "0x58843b36"


def release_input(creator):
    # Four-word head: offset to the one-payee array, zero salt, ETH asset, index zero.
    return (RELEASE + f"{128:064x}" + "0" * 64 * 3 + f"{1:064x}"
            + f"{int(creator, 16):064x}" + "0" * 64 + f"{100_000:064x}")


def forward_input():
    return FORWARD + "0" * 64 + "f" * 64


def self_test():
    def abi_inputs(filename, name):
        entries = [entry for entry in paid.load_json(paid.REPO_ABI / filename)
                   if entry.get("type") == "function" and entry.get("name") == name]
        paid.check(len(entries) == 1, f"missing ABI entry {filename}:{name}")
        return [item["type"] for item in entries[0]["inputs"]]

    assert abi_inputs("SplitLedger.json", "release") == ["tuple[]", "bytes32", "address", "uint256"]
    assert abi_inputs("GovernedVault.json", "forward") == ["address", "uint256"]
    for signature, selector in (
        ("release((uint256,address,uint32)[],bytes32,address,uint256)", RELEASE),
        ("forward(address,uint256)", FORWARD),
    ):
        paid.check(subprocess.check_output(["cast", "sig", signature], text=True).strip() == selector,
                   f"ABI selector changed: {signature}")
    creator = "0x" + "12" * 20
    words = paid.words("0x" + release_input(creator)[10:], 8)
    assert words == [128, 0, 0, 0, 1, int(creator, 16), 0, 100_000]
    assert paid.words("0x" + forward_input()[10:], 2) == [0, 2**256 - 1]


def checked_paid_totals(outcomes, pre, source, seller):
    paid.check(outcomes.get("deploymentConfirmed") is True
               and outcomes.get("chainId") == 11155111
               and outcomes.get("sourceCommit") == source
               and outcomes.get("shareDenominator") == 100_000,
               "paid outcomes source or chain differs")
    rows = outcomes.get("outcomes", [])
    paid.check(len(rows) == outcomes.get("outcomeCount") == 16,
               "need exactly 16 verified paid outcomes")
    paid.check({(row["kind"], row["fixtureIndex"], row["phase"]) for row in rows}
               == {(kind, index, phase) for kind in ("curated", "independent")
                   for index in range(4) for phase in ("original", "edition")},
               "paid outcomes omit or duplicate an r14 sale")
    vaults = outcomes["aggregate"]["sellerVaults"]
    paid.check(len(vaults) == 1 and paid.normal_address(vaults[0]["address"]) == seller,
               "paid outcomes seller vault differs")
    creator_sum = 0
    network_sum = 0
    for row in rows:
        paid.check(paid.normal_address(row["sellerVault"]) == seller,
                   "paid outcome has a different seller vault")
        price = int(row["paidWei"])
        creator = int(row["creatorWei"])
        network = int(row["networkWei"])
        paid.check(price > 0 and price == creator + network,
                   "paid outcome proceeds differ")
        creator_sum += creator
        network_sum += network
    paid.check(creator_sum == int(vaults[0]["expectedCreatorWei"])
               == int(pre["expectedCreatorCredit"])
               and network_sum == int(outcomes["aggregate"]["networkFeeWei"])
               == int(pre["expectedNetworkFees"]),
               "preflight does not match all 16 paid proceeds")
    return creator_sum, network_sum


def verify(record, state, pre, outcomes, rpc, record_path):
    source = paid.record_source(record)
    paid.check(paid.number(rpc.call("eth_chainId", [])) == 11155111, "RPC is not Sepolia")
    paid.check((REPO_ROOT / pre["record"]).resolve() == record_path.resolve(),
               "preflight names a different deployment record")
    creator = paid.normal_address(pre["creatorEoa"])
    safe = paid.normal_address(pre["networkSafe"])
    seller = paid.normal_address(pre["sellerVault"])
    fee_vault = paid.normal_address(pre["feeVault"])
    split_factory = paid.normal_address(record["SplitFactory"])
    escrow = paid.normal_address(record["RevenueEscrow"])
    paid.check(creator == paid.normal_address(state["addresses"]["artist"]),
               "creator address changed")
    paid.check(safe == NETWORK_SAFE, "unexpected network Safe")
    paid.check(fee_vault == paid.normal_address(record["FeeRecipientVault"])
               and split_factory == paid.normal_address(pre["splitLedger"]),
               "preflight vault or ledger differs from deployment")
    lo = paid.number(pre["block"])
    expected_creator, expected_network = checked_paid_totals(outcomes, pre, source, seller)
    paid.check(rpc.wallet_for(split_factory, creator, lo) == seller,
               "seller vault is not the deterministic single creator payee wallet")
    rows = {}
    for key, label in (("release", "r14-stream-release-0"),
                       ("forward", "r14-stream-forwardFees")):
        found = [row for row in state["txs"] if row.get("label") == label]
        paid.check(len(found) == 1, "missing or duplicate " + label)
        rows[key] = found[0]
    receipts = {key: rpc.receipt(row["hash"], row["block"]) for key, row in rows.items()}
    release, forward = receipts["release"], receipts["forward"]
    paid.check(paid.normal_address(release["from"]) == creator
               and paid.normal_address(release["to"]) == split_factory,
               "release sender or target differs")
    paid.check(paid.normal_address(forward["from"]) ==
               paid.normal_address(state["addresses"]["any"])
               and paid.normal_address(forward["to"]) == fee_vault,
               "forward sender or target differs")
    hi = paid.number(forward["blockNumber"])
    paid.check(lo < paid.number(release["blockNumber"]) <= hi,
               "receipt ordering differs")
    for key, row in rows.items():
        transaction = rpc.call("eth_getTransactionByHash", [row["hash"]])
        receipt = receipts[key]
        paid.check(transaction is not None
                   and transaction["hash"].lower() == row["hash"].lower()
                   and paid.normal_address(transaction["from"]) == paid.normal_address(receipt["from"])
                   and paid.normal_address(transaction["to"]) == paid.normal_address(receipt["to"])
                   and paid.number(transaction["value"]) == 0
                   and transaction["input"].lower() ==
                   (release_input(creator) if key == "release" else forward_input()),
                   "transaction identity, payment, or calldata differs")
    for address, field in ((creator, "creatorEoaBalance"),
                           (safe, "networkSafeBalance"),
                           (seller, "sellerVaultBalance"),
                           (fee_vault, "feeVaultBalance")):
        paid.check(rpc.balance(address, lo) == int(pre[field]),
                   "preflight balance differs for " + field)
    creator_after = rpc.balance(creator, hi)
    safe_after = rpc.balance(safe, hi)
    gas = paid.number(release["gasUsed"]) * paid.number(release["effectiveGasPrice"])
    creator_received = creator_after - int(pre["creatorEoaBalance"]) + gas
    network_received = safe_after - int(pre["networkSafeBalance"])
    paid.check(creator_received == expected_creator and network_received == expected_network,
               "gas-adjusted recipient balance delta differs")
    paid.check(rpc.balance(seller, hi) == 0 and rpc.balance(fee_vault, hi) == 0,
               "seller or fee vault retains funds")
    released, total = rpc.split_accounting(split_factory, seller, hi)
    paid.check(released == total == expected_creator, "split release counters differ")
    paid.check(rpc.contract_uint(split_factory, paid.OBSERVED, seller, hi) == expected_creator,
               "split observed receipts differ")
    for vault in (seller, fee_vault):
        paid.check(rpc.contract_uint(escrow, paid.OWED, vault, hi) == 0,
                   "escrow debt remains")
    return {"status": "verified", "chainId": 11155111, "sourceCommit": source,
            "fromBlock": lo, "toBlock": hi,
            "creator": creator, "networkSafe": safe, "sellerVault": seller,
            "feeVault": fee_vault, "creatorReceivedWei": str(creator_received),
            "networkReceivedWei": str(network_received), "creatorReleaseGasWei": str(gas),
            "creatorBalanceBeforeWei": pre["creatorEoaBalance"],
            "creatorBalanceAfterWei": str(creator_after),
            "networkBalanceBeforeWei": pre["networkSafeBalance"],
            "networkBalanceAfterWei": str(safe_after),
            "sellerVaultRemainingWei": "0", "feeVaultRemainingWei": "0",
            "sellerEscrowOwedWei": "0", "networkEscrowOwedWei": "0",
            "splitReleasedWei": str(total), "releaseTx": rows["release"]["hash"],
            "forwardTx": rows["forward"]["hash"]}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--record", type=Path)
    parser.add_argument("--flow", type=Path)
    parser.add_argument("--preflight", type=Path)
    parser.add_argument("--paid-outcomes", type=Path)
    parser.add_argument("--rpc", help="Sepolia RPC with historical eth_call support")
    parser.add_argument("--out", type=Path)
    parser.add_argument("--self-test", action="store_true")
    args = parser.parse_args()
    if args.self_test:
        self_test()
        print("withdrawal calldata self-test passed")
        return
    paid.check(all((args.record, args.flow, args.preflight, args.paid_outcomes,
                    args.rpc, args.out)),
               "--record, --flow, --preflight, --paid-outcomes, --rpc and --out are required")
    record = paid.load_json(args.record)
    state = paid.load_json(args.flow)
    pre = paid.load_json(args.preflight)
    outcomes = paid.load_json(args.paid_outcomes)
    result = verify(record, state, pre, outcomes, paid.Rpc(args.rpc), args.record)
    args.out.parent.mkdir(parents=True, exist_ok=True)
    args.out.write_text(json.dumps(result, indent=2) + "\n", encoding="utf-8")
    print(json.dumps({"status": "verified", "creatorReceivedWei": result["creatorReceivedWei"],
                      "networkReceivedWei": result["networkReceivedWei"]}))


if __name__ == "__main__":
    try:
        main()
    except (ValueError, KeyError, IndexError) as exc:
        print(f"FAIL: {exc}", file=sys.stderr)
        raise SystemExit(1) from None
