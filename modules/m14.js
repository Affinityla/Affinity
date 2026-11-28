
(()=>{const previous=navigate;navigate=function(m,scroll=true){if(sideModes.includes(m)){clearTimeout(sideTimer);side=null;}if(partyModes.includes(m)){clearTimeout(partyTimer);party=null;}if(challengeModes.includes(m))delete challenges[m];if(unitedModes.includes(m)){clearTimeout(unitedTimer);delete unitedRuns[m];}return previous(m,scroll);};})();
