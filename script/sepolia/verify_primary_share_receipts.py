"""Verify paid primary-share outcomes in the r14 eight-master Sepolia rehearsal.

Usage: python script/sepolia/verify_primary_share_receipts.py --record RECORD.json --curated-state CURATED.json --independent-state INDEPENDENT.json --rpc PUBLIC_SEPOLIA_RPC [--out RESULTS.json]
Use --self-test to check the parser, math, topics, selectors, and ABI layouts offline; live verification requires an RPC with historical eth_call support. This script reads chain state only and never signs or sends transactions.
"""

import argparse
import io
import json
import re
import subprocess
import sys
import time
import urllib.error
import urllib.request
from collections import defaultdict
from email.utils import parsedate_to_datetime
from pathlib import Path
from unittest.mock import patch

STARTED = "0x36e87edc6a9768b0cbf62a7a844b6d147adee3701d9778029ef463c3cf2df954"
SETTLED = "0x16010625338e58299cd56c138533827e742865fde105b0c14272c707dd971b20"
FORWARDED = "0x0571d85fc9cce8d2ebf18e983becef6cc884e37503f377f9b6383d65850f96d2"
ETH = "0x" + "00" * 20
ROYALTY_INFO = "0x2a55205a"
OBSERVED = "0xe37d1ff4"
OWED = "0x28079e4a"
AUCTION = "0x1200617f"
SETTLEMENT = "0x60ad2391"
CLEARING = "0x645c0d30"
OWNER_OF = "0x6352211e"
EDITION_BALANCE = "0x00fdd58e"
WALLET_FOR = "0x636cb6b3"
IS_WALLET = "0xce5570ec"
RELEASED = "0xe534df52"
TOTAL_RELEASED = "0x08e9648f"
CLAIM_BID = "0xd1fff934"
EXPECTED = {"curated": [25_000, 25_000, 70_000, 100_000],
            "independent": [10_000, 10_000, 70_000, 100_000]}
EXPECTED_SOURCE = "053291842d7eacdb6e29c484f36c1e36f476d21a"
EXPECTED_NAMESPACE = "0xa61c8c542c4f104de2f33d77f8f6b66b1fad493436c77616343203b4e5889677"
REPO_ABI = Path(__file__).resolve().parents[2] / "abi"


def check(condition, message):
    if not condition:
        raise ValueError(message)


def normal_address(value):
    check(isinstance(value, str) and re.fullmatch(r"0x[0-9a-fA-F]{40}", value),
          f"invalid address: {value}")
    return value.lower()


def number(value):
    return int(value, 16) if isinstance(value, str) and value.startswith("0x") else int(value)


def words(data, count):
    check(isinstance(data, str) and data.startswith("0x") and len(data) == 2 + count * 64,
          f"expected {count} ABI words, got {data!r}")
    return [int(data[2 + i * 64:2 + (i + 1) * 64], 16) for i in range(count)]


def topic_address(topic):
    check(len(topic) == 66 and int(topic[2:26], 16) == 0, "bad indexed address")
    return normal_address("0x" + topic[-40:])


def word_address(word):
    check(word >> 160 == 0, "bad ABI address")
    return normal_address(f"0x{word:040x}")


def split(price, share):
    check(0 <= price and 0 <= share <= 100_000, "invalid split inputs")
    creator = price * (100_000 - share) // 100_000
    return creator, price - creator


def public_numbers(value):
    if isinstance(value, dict):
        return {key: str(item) if key == "saleId" or key.endswith("Wei")
                else public_numbers(item) for key, item in value.items()}
    if isinstance(value, list):
        return [public_numbers(item) for item in value]
    return value


def rate_limit_delay(retry_after, retry_number):
    fallback = min(2 ** (retry_number - 1), 8)
    if retry_after:
        try:
            requested = float(retry_after)
        except ValueError:
            try:
                requested = parsedate_to_datetime(retry_after).timestamp() - time.time()
            except (TypeError, ValueError, OverflowError):
                requested = 0
        if requested > 0:
            return min(max(requested, fallback), 8)
    return fallback


def decode_sale(log):
    topics = log["topics"]
    check(len(topics) == 4 and topics[0].lower() == SETTLED, "bad SaleSettled topics")
    buyer, recipient, quantity, currency, price, seller, creator, fee_to, fee = words(
        log["data"], 9)
    check(word_address(currency) == ETH, "non-ETH sale")
    return {"saleId": number(topics[1]), "token": topic_address(topics[2]),
            "tokenId": number(topics[3]), "buyer": word_address(buyer),
            "recipient": word_address(recipient), "quantity": quantity, "price": price,
            "seller": word_address(seller), "creator": creator,
            "feeRecipient": word_address(fee_to), "fee": fee}


def decode_started(log):
    topics = log["topics"]
    check(len(topics) == 4 and topics[0].lower() == STARTED, "bad SaleStarted topics")
    return {"saleId": number(topics[1]), "token": topic_address(topics[2]),
            "tokenId": number(topics[3])}


class Rpc:
    def __init__(self, url):
        self.url = url
        self.id = 0
        self.last_request_at = 0.0

    def call(self, method, params):
        self.id += 1
        data = json.dumps({"jsonrpc": "2.0", "id": self.id, "method": method,
                           "params": params}).encode()
        request = urllib.request.Request(self.url, data=data,
                                         headers={"Content-Type": "application/json"})
        for attempt in range(5):
            pause = 0.25 - (time.monotonic() - self.last_request_at)
            if pause > 0:
                time.sleep(pause)
            self.last_request_at = time.monotonic()
            try:
                with urllib.request.urlopen(request, timeout=30) as response:
                    answer = json.load(response)
                break
            except urllib.error.HTTPError as exc:
                if exc.code != 429:
                    raise ValueError(f"RPC {method}: HTTP {exc.code}") from None
                if attempt == 4:
                    raise ValueError(f"RPC {method}: HTTP 429 after four retries") from None
                time.sleep(rate_limit_delay(exc.headers.get("Retry-After"), attempt + 1))
            except urllib.error.URLError:
                raise ValueError(f"RPC {method}: connection failed") from None
        if "error" in answer:
            error = answer["error"]
            detail = str(error).replace(self.url, "<RPC URL>")
            raise ValueError(f"RPC {method}: {detail}")
        return answer["result"]

    def receipt(self, tx_hash, recorded_block):
        receipt = self.call("eth_getTransactionReceipt", [tx_hash])
        check(receipt is not None and number(receipt["status"]) == 1, f"failed/missing {tx_hash}")
        check(receipt["transactionHash"].lower() == tx_hash.lower(),
              f"receipt transaction mismatch {tx_hash}")
        check(number(receipt["blockNumber"]) == number(recorded_block),
              f"record/RPC block mismatch {tx_hash}")
        return receipt

    def contract_uint(self, contract, selector, address, block):
        data = selector + "0" * 24 + address[2:] + "0" * 24 + ETH[2:]
        return number(self.call("eth_call", [{"to": contract, "data": data}, hex(block)]))

    def royalty(self, token, token_id, block):
        data = ROYALTY_INFO + f"{token_id:064x}" + f"{100_000:064x}"
        result = self.call("eth_call", [{"to": token, "data": data}, hex(block)])
        receiver, amount = words(result, 2)
        return word_address(receiver), amount

    def balance(self, address, block):
        return number(self.call("eth_getBalance", [address, hex(block)]))

    def fixed(self, contract, selector, sale_id, block, count):
        data = selector + f"{sale_id:064x}"
        return words(self.call("eth_call", [{"to": contract, "data": data}, hex(block)]), count)

    def token_owner(self, token, token_id, block):
        return word_address(self.fixed(token, OWNER_OF, token_id, block, 1)[0])

    def edition_balance(self, token, account, token_id, block):
        data = EDITION_BALANCE + f"{int(account, 16):064x}" + f"{token_id:064x}"
        return words(self.call("eth_call", [{"to": token, "data": data}, hex(block)]), 1)[0]

    def wallet_for(self, factory, creator, block):
        # One static Payee tuple in a dynamic array, followed by bytes32(0) salt.
        data = WALLET_FOR + f"{64:064x}" + "0" * 64 + f"{1:064x}"
        data += f"{int(creator, 16):064x}" + "0" * 64 + f"{100_000:064x}"
        result = self.call("eth_call", [{"to": factory, "data": data}, hex(block)])
        return word_address(words(result, 1)[0])

    def split_accounting(self, factory, wallet, block):
        wallet_arg = f"{int(wallet, 16):064x}"
        deployed = self.call("eth_call", [{"to": factory,
                                            "data": IS_WALLET + wallet_arg}, hex(block)])
        check(words(deployed, 1)[0] == 1, f"seller is not a deployed split wallet {wallet}")
        args = wallet_arg + "0" * 64
        released = self.call("eth_call", [{"to": factory,
                                            "data": RELEASED + args + "0" * 64}, hex(block)])
        total = self.call("eth_call", [{"to": factory,
                                         "data": TOTAL_RELEASED + args}, hex(block)])
        return words(released, 1)[0], words(total, 1)[0]

    def forwarded(self, vault, lo, hi):
        logs = self.call("eth_getLogs", [{"address": vault, "fromBlock": hex(lo),
                                        "toBlock": hex(hi), "topics": [FORWARDED]}])
        return sum(words(log["data"], 1)[0] for log in logs
                   if len(log["topics"]) == 3 and number(log["topics"][1]) == 0)


def receipt_events(receipt, address, topic):
    return [log for log in receipt["logs"] if normal_address(log["address"]) == address
            and log["topics"] and log["topics"][0].lower() == topic]


def load_json(path):
    with open(path, encoding="utf-8") as handle:
        return json.load(handle)


def record_source(record):
    check(record.get("confirmed") is True, "deployment record is not confirmed")
    check(number(record.get("chainId", 0)) == 11155111, "deployment record is not Sepolia")
    check(record.get("instance") == "sepolia-r14", "deployment record is not r14")
    namespace = record.get("namespace")
    check(isinstance(namespace, str) and namespace.lower() == EXPECTED_NAMESPACE,
          "deployment record namespace differs from r14")
    source = record.get("sourceCommit")
    check(isinstance(source, str) and re.fullmatch(r"[0-9a-fA-F]{40}", source),
          "deployment record needs a source commit SHA")
    check(source.lower() == EXPECTED_SOURCE, "deployment record source differs from r14")
    return EXPECTED_SOURCE


def state_tx_map(state):
    txs = {}
    for row in state.get("txs", []):
        tx_hash = row.get("hash")
        if tx_hash:
            check(tx_hash not in txs, f"duplicate recorded tx {tx_hash}")
            txs[tx_hash] = row
    return txs


def fixture_starts(rpc, rows, auction, kind, token):
    starts = {}
    pattern = (r"(?:saleStarter|startWithBid|start)-(\d+)$" if kind == "curated"
               else r"independentStart(?:WithBid)?-work-(\d+)$")
    for row in rows:
        match = re.search(pattern, row.get("label", ""))
        if not match or number(row.get("status", 0)) != 1:
            continue
        index = int(match.group(1))
        if index not in range(4):
            continue
        receipt = rpc.receipt(row["hash"], row["block"])
        found = [decode_started(log) for log in receipt_events(receipt, auction, STARTED)
                 if topic_address(log["topics"][2]) == token]
        check(len(found) == 1 and index not in starts, f"ambiguous start {kind}/{index}")
        starts[index] = (found[0], number(row["block"]))
    check(set(starts) == set(range(4)), f"missing {kind} starts: {set(range(4)) - set(starts)}")
    return starts


def snapshots_for(state, sale_id):
    return [v for v in state.get("notes", {}).get("snapshots", {}).values()
            if isinstance(v, dict) and str(v.get("saleId")) == str(sale_id)]


def check_snapshots(state, sale_id, share, royalty, phase):
    snapshots = snapshots_for(state, sale_id)
    for snap in snapshots:
        check(number(snap["feeShare"]) == share, f"{phase} snapshot share {sale_id}")
        check((normal_address(snap["royaltyReceiver"]), number(snap["royaltyRate"])) == royalty,
              f"{phase} snapshot royalty changed {sale_id}")
    return len(snapshots)


def check_sale_association(sale, phase, event, original):
    check(word_address(sale[0]) == event["token"] and sale[1] == event["tokenId"],
          f"{phase} sale token does not match settled event")
    if phase == "edition":
        check(word_address(sale[2]) == original["token"] and sale[3] == original["saleId"],
              "edition sale does not match original work")


def claimed_edition(rpc, state, token_id, sale_id, adapter, bidder, settled_block):
    suffix = f"-claimBid-{token_id}-1"
    matches = [row for row in state["txs"] if row.get("label", "").endswith(suffix)
               and number(row.get("status", 0)) == 1]
    bound = []
    for row in matches:
        receipt = rpc.receipt(row["hash"], row["block"])
        if normal_address(receipt["to"]) == adapter:
            bound.append((row, receipt))
    check(len(bound) == 1, f"need one successful claim for sale {sale_id} on {adapter}")
    row, receipt = bound[0]
    check(number(row["block"]) >= settled_block and
          normal_address(receipt["from"]) == bidder,
          f"claim does not belong to bidder/edition sale {sale_id}")
    transaction = rpc.call("eth_getTransactionByHash", [row["hash"]])
    expected_input = CLAIM_BID + f"{sale_id:064x}" + f"{1:064x}" + f"{int(bidder, 16):064x}"
    check(transaction is not None and transaction["hash"].lower() == row["hash"].lower()
          and normal_address(transaction["to"]) == adapter
          and normal_address(transaction["from"]) == bidder
          and transaction["input"].lower() == expected_input,
          f"claim calldata does not match sale/bid/bidder {sale_id}")
    return row


def check_fixture(rpc, record, state, kind, starts, grouped):
    auction = normal_address(record["EnglishAuction"])
    adapter = normal_address(record["UniformEditionAuction" if kind == "curated"
                            else "IndependentEditionAuction"])
    editions = normal_address(record["StreamEditions6529"] if kind == "curated"
                              else state["notes"]["independentEditions"])
    royalty_baseline = {"original": None, "edition": None}
    bidder = normal_address(state["addresses"]["bidder1"])
    creator_account = normal_address(state["addresses"]["artist"])
    expected_wallet = rpc.wallet_for(normal_address(record["SplitFactory"]),
                                     creator_account, starts[0][1])
    checked = []
    snapshot_count = 0
    for index in range(4):
        original, start_block = starts[index]
        token_id = original["tokenId"]
        share = EXPECTED[kind][index]
        for phase, address, token in (("original", auction, original["token"]),
                                      ("edition", adapter, editions)):
            key = (address, token, token_id)
            matches = grouped.get(key, [])
            check(len(matches) == 1, f"need one settled {kind}/{index}/{phase}, found {len(matches)}")
            event, block, tx_hash = matches[0]
            check(event["saleId"] == original["saleId"] if phase == "original" else True,
                  f"original sale ID changed {kind}/{index}")
            check(event["price"] == event["creator"] + event["fee"], "event sum mismatch")
            creator, fee = split(event["price"], share)
            check((event["creator"], event["fee"]) == (creator, fee),
                  f"wrong paid split {kind}/{index}/{phase}")
            check(event["seller"] == expected_wallet,
                  f"seller is not the single creator payee wallet {kind}/{index}/{phase}")
            sale = rpc.fixed(address, AUCTION, event["saleId"], block,
                             10 if phase == "original" else 20)
            check_sale_association(sale, phase, event, original)
            if phase == "original":
                check(sale[3] == share and word_address(sale[2]) == event["seller"]
                      and sale[9] == 4 and sale[6] == event["price"],
                      f"original sale state/bid/terms {kind}/{index}")
                check(event["quantity"] == 1 and event["price"] > 0,
                      f"original is not a paid one-copy sale {kind}/{index}")
                check(event["buyer"] == bidder and event["recipient"] == bidder
                      and word_address(sale[4]) == bidder and word_address(sale[5]) == bidder,
                      f"original winner/recipient is not bidder1 {kind}/{index}")
                check(rpc.token_owner(token, token_id, block) == bidder,
                      f"bidder1 does not own original {kind}/{index}")
                custody_tx, custody_block, custody_balance = tx_hash, block, 1
            else:
                check(sale[4] == 4 and word_address(sale[12]) == event["seller"]
                      and sale[14] == share, f"edition sale state/terms {kind}/{index}")
                check(event["quantity"] == 2 and event["price"] > 0,
                      f"edition is not a paid sale {kind}/{index}")
                claim = claimed_edition(rpc, state, token_id, event["saleId"],
                                        adapter, bidder, block)
                custody_tx, custody_block = claim["hash"], number(claim["block"])
                custody_balance = rpc.edition_balance(token, bidder, token_id, custody_block)
                check(custody_balance == event["quantity"],
                      f"bidder1 edition balance differs from claimed quantity {kind}/{index}")
            check(event["feeRecipient"] == normal_address(record["FeeRecipientVault"])
                  if fee else event["feeRecipient"] == ETH,
                  f"network recipient {kind}/{index}/{phase}")
            opened = grouped.get(("open", token, token_id), []) if phase == "edition" else []
            check(phase == "original" or len(opened) == 1,
                  f"need one edition open {kind}/{index}")
            first_block = start_block if phase == "original" else opened[0][1]
            before = rpc.royalty(token, token_id, first_block)
            after = rpc.royalty(token, token_id, block)
            check(before == after, f"royalty changed {kind}/{index}/{phase}")
            if royalty_baseline[phase] is None:
                royalty_baseline[phase] = before
            check(before == royalty_baseline[phase], f"share altered royalty {kind}/{index}/{phase}")
            matched_snapshots = check_snapshots(state, event["saleId"], share, before, phase)
            snapshot_count += matched_snapshots
            unit_price = None
            if phase == "edition":
                check(len(opened) == 1 and opened[0][0]["saleId"] == event["saleId"],
                      f"edition open/sale ID mismatch {kind}/{index}")
                settled = rpc.fixed(address, SETTLEMENT, event["saleId"], block, 8)
                check(settled[0] == event["quantity"] and
                      settled[0] * settled[2] == event["price"],
                      f"edition count times unit price mismatch {kind}/{index}")
                clearing = rpc.fixed(address, CLEARING, event["saleId"], block, 10)
                check(clearing[0] == settled[0] and clearing[2] == settled[2]
                      and clearing[3] == event["price"] and clearing[4] == event["fee"],
                      f"edition clearing revenue/network fee mismatch {kind}/{index}")
                check(event["buyer"] == ETH and event["recipient"] == ETH,
                      f"edition buyer/recipient {kind}/{index}")
                unit_price = settled[2]
            checked.append((kind, index, phase, event, block, tx_hash,
                            matched_snapshots, before, unit_price,
                            custody_tx, custody_block, custody_balance))
    return checked, snapshot_count


def reconcile(rpc, record, checked):
    blocks = [row[4] for row in checked]
    lo, hi = min(blocks) - 1, max(blocks)
    ledger = normal_address(record["SplitFactory"])
    escrow = normal_address(record["RevenueEscrow"])
    fee_vault = normal_address(record["FeeRecipientVault"])
    sellers = defaultdict(int)
    fees = 0
    for row in checked:
        event = row[3]
        sellers[event["seller"]] += event["creator"]
        fees += event["fee"]
    seller_results = []
    for seller, amount in sellers.items():
        before = rpc.contract_uint(ledger, OBSERVED, seller, lo)
        after = rpc.contract_uint(ledger, OBSERVED, seller, hi)
        credit_before = rpc.contract_uint(escrow, OWED, seller, lo)
        credit_after = rpc.contract_uint(escrow, OWED, seller, hi)
        check(after + credit_after - before - credit_before == amount,
              f"shared seller vault {seller} cumulative receipts do not equal {amount}; check outside deposits")
        released, total_released = rpc.split_accounting(ledger, seller, hi)
        check(released == total_released and released <= after,
              f"single creator payee release accounting differs from wallet receipts {seller}")
        seller_results.append({"address": seller, "expectedCreatorWei": amount,
                               "observedDeltaWei": after - before,
                               "escrowOwedDeltaWei": credit_after - credit_before,
                               "singlePayeeReleasedWei": released,
                               "totalReleasedWei": total_released})
    before = rpc.balance(fee_vault, lo) + rpc.contract_uint(escrow, OWED, fee_vault, lo)
    after = rpc.balance(fee_vault, hi) + rpc.contract_uint(escrow, OWED, fee_vault, hi)
    forwarded = rpc.forwarded(fee_vault, lo + 1, hi)
    check(after - before + forwarded == fees,
          f"network vault receipts {after-before+forwarded} != paid fees {fees}")
    return {"fromBlockExclusive": lo, "toBlockInclusive": hi,
            "sellerVaults": sorted(seller_results, key=lambda row: row["address"]),
            "networkFeeWei": fees, "feeVaultBalanceDeltaWei": after - before,
            "feeVaultEscrowOwedDeltaWei": rpc.contract_uint(escrow, OWED, fee_vault, hi)
            - rpc.contract_uint(escrow, OWED, fee_vault, lo),
            "feeVaultForwardedWei": forwarded}


def self_test():
    assert [rate_limit_delay(None, n) for n in range(1, 5)] == [1, 2, 4, 8]
    assert rate_limit_delay("3", 1) == 3
    assert rate_limit_delay("120", 1) == 8
    assert rate_limit_delay("invalid", 2) == 2
    responses = iter([urllib.error.HTTPError("https://example.invalid", 429, "rate limit",
                                             {"Retry-After": "3"}, None),
                      io.BytesIO(b'{"result":"0x1"}')])
    sleeps = []

    def fake_open(_request, timeout):
        assert timeout == 30
        response = next(responses)
        if isinstance(response, Exception):
            raise response
        return response

    with (patch.object(urllib.request, "urlopen", side_effect=fake_open),
          patch.object(time, "sleep", side_effect=sleeps.append)):
        assert Rpc("https://example.invalid").call("eth_chainId", []) == "0x1"
    assert 3 in sleeps
    large = 2**200 + 13
    portable = public_numbers({"saleId": large, "paidWei": large,
                               "outcomes": [{"networkWei": 7, "block": 12,
                                             "primaryNetworkShare": 100_000}]})
    assert portable == {"saleId": str(large), "paidWei": str(large),
                        "outcomes": [{"networkWei": "7", "block": 12,
                                      "primaryNetworkShare": 100_000}]}
    assert record_source({"confirmed": True, "chainId": 11155111,
                          "instance": "sepolia-r14", "namespace": EXPECTED_NAMESPACE,
                          "sourceCommit": EXPECTED_SOURCE}) == EXPECTED_SOURCE
    for changed in ({"confirmed": False}, {"chainId": 1}, {"instance": "sepolia-r13"},
                    {"namespace": "0x" + "0" * 64}, {"sourceCommit": "0" * 40}):
        candidate = {"confirmed": True, "chainId": 11155111,
                     "instance": "sepolia-r14", "namespace": EXPECTED_NAMESPACE,
                     "sourceCommit": EXPECTED_SOURCE}
        candidate.update(changed)
        try:
            record_source(candidate)
        except ValueError:
            pass
        else:
            raise AssertionError(f"accepted changed record field: {next(iter(changed))}")
    assert split(0, 100_000) == (0, 0)
    assert split(3, 25_000) == (2, 1)
    assert split(3, 70_000) == (0, 3)
    event = {"topics": [SETTLED, "0x" + "00" * 31 + "01", "0x" + "00" * 12 + "11" * 20,
                        "0x" + "00" * 31 + "02"],
             "data": "0x" + "".join(f"{x:064x}" for x in
                                   (0, 0, 1, 0, 3, 0x22, 2, 0x33, 1))}
    decoded = decode_sale(event)
    assert decoded["price"] == 3 and decoded["creator"] == 2 and decoded["fee"] == 1
    started = decode_started({"topics": [STARTED, event["topics"][1], event["topics"][2],
                                           event["topics"][3]]})
    assert (started["saleId"], started["tokenId"]) == (1, 2)
    assert decoded["token"] == started["token"]
    english = [0] * 10
    english[0], english[1] = int(decoded["token"], 16), decoded["tokenId"]
    check_sale_association(english, "original", decoded, started)
    edition = [0] * 20
    edition_token = "0x" + "44" * 20
    edition_event = dict(decoded, token=edition_token)
    edition[0], edition[1] = int(edition_token, 16), decoded["tokenId"]
    edition[2], edition[3] = int(started["token"], 16), started["saleId"]
    check_sale_association(edition, "edition", edition_event, started)
    for changed in ((english, 1, 3), (edition, 3, 9)):
        sale, position, value = changed
        candidate = sale.copy()
        candidate[position] = value
        try:
            check_sale_association(candidate, "original" if len(sale) == 10 else "edition",
                                   decoded if len(sale) == 10 else edition_event, started)
        except ValueError:
            pass
        else:
            raise AssertionError("accepted changed sale association")
    class FakeRpc:
        def __init__(self, tamper_sale=False):
            self.tamper_sale = tamper_sale

        def receipt(self, tx_hash, block):
            assert block == 9
            adapter = "0x" + ("56" if tx_hash == "0x" + "12" * 32 else "57") * 20
            return {"from": "0x" + "34" * 20, "to": adapter}

        def call(self, method, params):
            assert method == "eth_getTransactionByHash" and params == ["0x" + "12" * 32]
            return {"hash": params[0], "from": "0x" + "34" * 20,
                    "to": "0x" + "56" * 20,
                    "input": CLAIM_BID + f"{(8 if self.tamper_sale else 7):064x}"
                    + f"{1:064x}" + f"{int('0x' + '34' * 20, 16):064x}"}

    state = {"txs": [{"label": "r14-stream-claimBid-2-1", "hash": "0x" + "12" * 32,
                      "block": 9, "status": "0x1"},
                     {"label": "r14-independent-claimBid-2-1", "hash": "0x" + "13" * 32,
                      "block": 9, "status": "0x1"}]}
    assert claimed_edition(FakeRpc(), state, 2, 7, "0x" + "56" * 20,
                           "0x" + "34" * 20, 8)["block"] == 9
    try:
        claimed_edition(FakeRpc(), state, 2, 7, "0x" + "56" * 20,
                        "0x" + "33" * 20, 8)
    except ValueError:
        pass
    else:
        raise AssertionError("accepted claim from wrong bidder")
    try:
        claimed_edition(FakeRpc(tamper_sale=True), state, 2, 7, "0x" + "56" * 20,
                        "0x" + "34" * 20, 8)
    except ValueError:
        pass
    else:
        raise AssertionError("accepted claim for wrong sale")
    self_test_abi()
    print("parser/math self-test passed")


def self_test_abi():
    def entry(filename, kind, name):
        matches = [item for item in load_json(REPO_ABI / filename)
                   if item.get("type") == kind and item.get("name") == name]
        check(len(matches) == 1, f"ABI entry {filename}:{name}")
        return matches[0]

    def cast_hash(command, signature):
        return subprocess.check_output(["cast", command, signature], text=True).strip().lower()

    def signature(item):
        def canonical(field):
            field_type = field["type"]
            if field_type.startswith("tuple"):
                return "(" + ",".join(canonical(x) for x in field["components"]) + ")" + field_type[5:]
            return field_type
        return item["name"] + "(" + ",".join(canonical(x) for x in item["inputs"]) + ")"

    def size(field):
        if field["type"] == "tuple":
            return sum(size(child) for child in field["components"])
        check("[" not in field["type"] and field["type"] not in ("bytes", "string"),
              "dynamic ABI return in fixed-word checker")
        return 1

    for filename in ("EnglishAuction.json", "UniformEditionAuction.json",
                     "IndependentEditionAuction.json"):
        for name, topic, indexed, data_words in (("SaleStarted", STARTED, 3, 5),
                                                  ("SaleSettled", SETTLED, 3, 9)):
            item = entry(filename, "event", name)
            check(cast_hash("keccak", signature(item)) == topic,
                  f"event topic mismatch {filename}:{name}")
            check(sum(bool(x.get("indexed")) for x in item["inputs"]) == indexed
                  and len(item["inputs"]) - indexed == data_words,
                  f"event ABI word count {filename}:{name}")
    forwarded = entry("GovernedVault.json", "event", "Forwarded")
    check(cast_hash("keccak", signature(forwarded)) == FORWARDED
          and sum(bool(x.get("indexed")) for x in forwarded["inputs"]) == 2,
          "Forwarded ABI mismatch")
    for filename, name, selector, count in (
        ("EnglishAuction.json", "auction", AUCTION, 10),
        ("UniformEditionAuctionLens.json", "auction", AUCTION, 20),
        ("IndependentEditionAuctionLens.json", "auction", AUCTION, 20),
        ("UniformEditionAuctionLens.json", "settlement", SETTLEMENT, 8),
        ("IndependentEditionAuctionLens.json", "settlement", SETTLEMENT, 8),
        ("UniformEditionAuctionLens.json", "clearing", CLEARING, 10),
        ("IndependentEditionAuctionLens.json", "clearing", CLEARING, 10),
        ("UniformEditionAuction.json", "claimBid", CLAIM_BID, 2),
        ("IndependentEditionAuction.json", "claimBid", CLAIM_BID, 2),
        ("SplitLedger.json", "observed", OBSERVED, 1),
        ("SplitLedger.json", "walletFor", WALLET_FOR, 1),
        ("SplitLedger.json", "isWallet", IS_WALLET, 1),
        ("SplitLedger.json", "released", RELEASED, 1),
        ("SplitLedger.json", "totalReleased", TOTAL_RELEASED, 1),
        ("RevenueEscrow.json", "owed", OWED, 1),
        ("Stream6529.json", "ownerOf", OWNER_OF, 1),
        ("IndependentStream6529.json", "ownerOf", OWNER_OF, 1),
        ("StreamEditions6529.json", "balanceOf", EDITION_BALANCE, 1),
        ("IndependentStreamEditions6529.json", "balanceOf", EDITION_BALANCE, 1),
        ("Stream6529.json", "royaltyInfo", ROYALTY_INFO, 2),
        ("IndependentStream6529.json", "royaltyInfo", ROYALTY_INFO, 2),
        ("StreamEditions6529.json", "royaltyInfo", ROYALTY_INFO, 2),
        ("IndependentStreamEditions6529.json", "royaltyInfo", ROYALTY_INFO, 2),
    ):
        item = entry(filename, "function", name)
        check(cast_hash("sig", signature(item)) == selector,
              f"selector mismatch {filename}:{name}")
        check(sum(size(output) for output in item["outputs"]) == count,
              f"return word count {filename}:{name}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--record", type=Path, help="deployment address manifest JSON")
    parser.add_argument("--curated-state", type=Path, help="r14 curated flow state JSON")
    parser.add_argument("--independent-state", type=Path, help="r14 Independent flow state JSON")
    parser.add_argument("--rpc", help="public Sepolia JSON-RPC URL; historical eth_call required")
    parser.add_argument("--out", type=Path, help="write verified public JSON results")
    parser.add_argument("--self-test", action="store_true")
    args = parser.parse_args()
    if args.self_test:
        self_test()
        return
    check(all((args.record, args.curated_state, args.independent_state, args.rpc)),
          "--record, --curated-state, --independent-state and --rpc are required")
    record = load_json(args.record)
    source_commit = record_source(record)
    states = {"curated": load_json(args.curated_state),
              "independent": load_json(args.independent_state)}
    rpc = Rpc(args.rpc)
    check(number(rpc.call("eth_chainId", [])) == 11155111, "RPC is not Sepolia")
    auction = normal_address(record["EnglishAuction"])
    starts = {
        "curated": fixture_starts(rpc, states["curated"]["txs"], auction, "curated",
                                  normal_address(record["Stream6529"])),
        "independent": fixture_starts(rpc, states["independent"]["txs"], auction, "independent",
                                      normal_address(states["independent"]["notes"]["independentToken"]))
    }
    adapters = {normal_address(record[name]) for name in
                ("EnglishAuction", "UniformEditionAuction", "IndependentEditionAuction")}
    grouped = defaultdict(list)
    seen = set()
    for kind, state in states.items():
        for row in state["txs"]:
            if number(row.get("status", 0)) != 1 or row["hash"] in seen:
                continue
            seen.add(row["hash"])
            label = row.get("label", "").lower()
            if "settle" not in label and "openedition" not in label:
                continue
            receipt = rpc.receipt(row["hash"], row["block"])
            for log in receipt["logs"]:
                address = normal_address(log["address"])
                if address not in adapters or not log["topics"]:
                    continue
                topic = log["topics"][0].lower()
                if topic == SETTLED:
                    event = decode_sale(log)
                    grouped[(address, event["token"], event["tokenId"])].append(
                        (event, number(row["block"]), row["hash"]))
                if topic == STARTED and "openedition" in label:
                    event = decode_started(log)
                    grouped[("open", event["token"], event["tokenId"])].append(
                        (event, number(row["block"])))
    all_checked = []
    snapshots = 0
    snapshot_counts = {}
    for kind in ("curated", "independent"):
        checked, count = check_fixture(rpc, record, states[kind], kind, starts[kind], grouped)
        all_checked.extend(checked)
        snapshots += count
        snapshot_counts[kind] = count
        for _, index, phase, event, *_ in checked:
            print(f"{kind} #{index} {phase}: paid={event['price']} creator={event['creator']} "
                  f"network={event['fee']} seller={event['seller']}")
    check(len(all_checked) == 16, "expected 16 paid original and edition outcomes")
    totals = reconcile(rpc, record, all_checked)
    outcomes = []
    for (kind, index, phase, event, block, tx_hash, count, royalty, unit_price,
         custody_tx, custody_block, custody_balance) in all_checked:
        outcome = {"kind": kind, "fixtureIndex": index, "phase": phase,
                   "primaryNetworkShare": EXPECTED[kind][index], "saleId": event["saleId"],
                   "token": event["token"], "tokenId": event["tokenId"],
                   "settlementTx": tx_hash, "block": block, "quantity": event["quantity"],
                   "paidWei": event["price"], "creatorWei": event["creator"],
                   "networkWei": event["fee"], "sellerVault": event["seller"],
                   "networkVault": event["feeRecipient"], "royaltyReceiver": royalty[0],
                   "royaltyRateAt100000": royalty[1], "matchingSavedSnapshots": count,
                   "custodyTx": custody_tx, "custodyBlock": custody_block,
                   "bidder1Balance": custody_balance}
        if unit_price is not None:
            outcome["editionUnitPriceWei"] = unit_price
        outcomes.append(outcome)
    result = {"chainId": 11155111, "deploymentConfirmed": True,
              "shareDenominator": 100_000,
              "sourceCommit": source_commit, "outcomeCount": len(outcomes),
              "outcomes": outcomes, "aggregate": totals,
              "matchingSavedSnapshots": snapshots, "snapshotCounts": snapshot_counts}
    if args.out:
        args.out.parent.mkdir(parents=True, exist_ok=True)
        args.out.write_text(json.dumps(public_numbers(result), indent=2) + "\n", encoding="utf-8")
    print(f"PASS: {len(all_checked)} settled sale outcomes, {len(totals['sellerVaults'])} shared seller vaults, "
          f"network={totals['networkFeeWei']}, forwarded={totals['feeVaultForwardedWei']}, "
          f"matching snapshots={snapshots}")
    if snapshots == 0:
        print("NOTE: no saved flow snapshots matched sale IDs; historical royaltyInfo was checked instead")
    print("NOTE: original ownership and bidder1 edition balances were checked at recorded receipt blocks")


if __name__ == "__main__":
    try:
        main()
    except (ValueError, KeyError, IndexError, urllib.error.URLError) as exc:
        print(f"FAIL: {exc}", file=sys.stderr)
        sys.exit(1)
