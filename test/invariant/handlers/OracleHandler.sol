/**
 * Created by Pragma Labs
 * SPDX-License-Identifier: BUSL-1.1
 */
pragma solidity ^0.8.0;

import { ArcadiaOracle } from "../../utils/mocks/oracles/ArcadiaOracle.sol";
import { BaseHandler } from "./BaseHandler.sol";
import { Ledger } from "./Ledger.sol";
import { SequencerUptimeOracle } from "../../utils/mocks/oracles/SequencerUptimeOracle.sol";

/**
 * @notice Moves the prices, the rounds of the oracles, the status of the sequencer and the time.
 */
contract OracleHandler is BaseHandler {
    /* //////////////////////////////////////////////////////////////
                                CONSTANTS
    ////////////////////////////////////////////////////////////// */

    uint256 internal constant MAX_PRICE_MOVE = 2;

    /* //////////////////////////////////////////////////////////////
                                VARIABLES
    ////////////////////////////////////////////////////////////// */

    Ledger internal immutable LEDGER;
    address internal immutable TRANSMITTER;

    /* //////////////////////////////////////////////////////////////
                               CONSTRUCTOR
    ////////////////////////////////////////////////////////////// */

    constructor(Ledger ledger, address transmitter) {
        LEDGER = ledger;
        TRANSMITTER = transmitter;
    }

    /* //////////////////////////////////////////////////////////////
                                 ACTIONS
    ////////////////////////////////////////////////////////////// */

    function movePrice(uint256 oracleSeed, uint256 rate) external countCall(this.movePrice.selector) advanceBlock {
        address oracle = LEDGER.oracleAt(oracleSeed);
        uint256 oldRate = LEDGER.rateOf(oracle);
        rate = _isIllegal(rate)
            ? bound(rate, 0, LEDGER.MAX_RATE() >> (_nextSeed(rate) / ILLEGAL_ODDS) % 96)
            : bound(rate, oldRate / MAX_PRICE_MOVE, oldRate * MAX_PRICE_MOVE);

        uint256 unit = 10 ** (18 - ArcadiaOracle(oracle).decimals());
        LEDGER.setRate(oracle, rate / unit * unit);
        if (!LEDGER.areRatesInRange()) LEDGER.setRate(oracle, oldRate);
        _transmit(oracle);
        successes[this.movePrice.selector]++;
    }

    function breakRound(uint256 oracleSeed, uint256 answer) external countCall(this.breakRound.selector) advanceBlock {
        ArcadiaOracle oracle = ArcadiaOracle(LEDGER.oracleAt(oracleSeed));
        if (_nextSeed(answer) % 2 == 0) {
            oracle.setLatestRoundId(0);
        } else {
            vm.prank(TRANSMITTER);
            oracle.transmit(-int256(bound(answer, 1, uint256(type(int256).max))));
        }
        successes[this.breakRound.selector]++;
    }

    function postRounds() external countCall(this.postRounds.selector) advanceBlock {
        _transmitAll();
        successes[this.postRounds.selector]++;
    }

    function passTime(uint256 time) external countCall(this.passTime.selector) advanceBlock {
        uint256 cutOffTime = LEDGER.CUT_OFF_TIME();
        if (_isIllegal(time)) {
            vm.warp(vm.getBlockTimestamp() + cutOffTime);
        } else {
            vm.warp(vm.getBlockTimestamp() + bound(time, 1, cutOffTime));
            _transmitAll();
        }
        successes[this.passTime.selector]++;
    }

    function setSequencerStatus(uint256 seed) external countCall(this.setSequencerStatus.selector) advanceBlock {
        SequencerUptimeOracle oracle = SequencerUptimeOracle(LEDGER.sequencerUptimeOracle());
        bool isDown;
        try oracle.latestRoundData() returns (uint80, int256 answer, uint256, uint256, uint80) {
            isDown = answer == 1;
        } catch { }
        seed = _nextSeed(seed);
        if (seed % 8 == 0) oracle.setRevertsFlag(true);
        else if (isDown) oracle.setLatestRoundData(0, vm.getBlockTimestamp());
        else if (seed % ILLEGAL_ODDS == 1) oracle.setLatestRoundData(1, vm.getBlockTimestamp());
        successes[this.setSequencerStatus.selector]++;
    }

    /* //////////////////////////////////////////////////////////////
                             HELPER FUNCTIONS
    ////////////////////////////////////////////////////////////// */

    function _transmitAll() internal {
        for (uint256 i; i < LEDGER.oraclesLength(); ++i) {
            _transmit(LEDGER.oracles(i));
        }
    }

    function _transmit(address oracle) internal {
        uint256 answer = LEDGER.rateOf(oracle) / 10 ** (18 - ArcadiaOracle(oracle).decimals());
        vm.prank(TRANSMITTER);
        ArcadiaOracle(oracle).transmit(int256(answer));
    }
}
