// pasm.js - a CodeMirror stream mode for Propeller assembly (PASM and
// PASM2), as used in Catalina's .s files, Spin DAT sections and p2asm.

const words = (s) => new Set(s.split(/\s+/).filter(Boolean));

// Propeller 1 and Propeller 2 instructions
const instructions = words(`
  abs absneg add addct1 addct2 addct3 addpix adds addsx addx akpin allowi
  altb altd altgb altgn altgw alti altr alts altsb altsn altsw and andn
  augd augs bitc bitgt bith bitl bitnc bitnot bitnz bitrnd bitz blnpix
  bmask brk call calla callb calld callpa callpb cmp cmpm cmpr cmps cmpsub
  cmpsx cmpx cogatn cogbrk cogid coginit cogstop crcbit crcnib decmod decod
  dirc dirh dirl dirnc dirnot dirnz dirrnd dirz djf djnf djns djnz djz
  drvc drvh drvl drvnc drvnot drvnz drvrnd drvz encod execf fblock fge fges
  fle fles fltc flth fltl fltnc fltnot fltnz fltrnd fltz getbrk getbyte
  getct getnib getptr getqx getqy getrnd getscp getword getxacc hubop
  hubset ijnz ijz incmod jatn jct1 jct2 jct3 jfbw jint jmp jmprel jnatn
  jnct1 jnct2 jnct3 jnfbw jnint jnpat jnqmt jnse1 jnse2 jnse3 jnse4 jnxfi
  jnxmt jnxrl jnxro jpat jqmt jse1 jse2 jse3 jse4 jxfi jxmt jxrl jxro
  loc locknew lockrel lockret lockset locktry max maxs min mins mixpix mov
  movbyts muls mulpix mul muxc muxnc muxnibs muxnits muxnz muxq muxz neg
  negc negnc negnz negz nixint1 nixint2 nixint3 nop not ones or outc outh
  outl outnc outnot outnz outrnd outz pollatn pollct1 pollct2 pollct3
  pollfbw pollint pollpat pollqmt pollse1 pollse2 pollse3 pollse4 pollxfi
  pollxmt pollxrl pollxro pop popa popb push pusha pushb qdiv qexp qfrac
  qlog qmul qrotate qsqrt qvector rcl rcr rczl rczr rdbyte rdfast rdlong
  rdlut rdpin rdword rep resi0 resi1 resi2 resi3 ret reta retb reti0 reti1
  reti2 reti3 rev rfbyte rflong rfvar rfvars rfword rgbexp rgbsqz rol
  rolbyte rolnib rolword ror rqpin sal sar sca scas setbyte setcfrq setci
  setcmod setcq setcy setd setdacs setint1 setint2 setint3 setluts setnib
  setpat setpiv setq setq2 setr sets setscp setse1 setse2 setse3 setse4
  setword setxfrq seussf seussr shl shr signx skip skipf splitb splitw
  stalli sub subr subs subsx subx sumc sumnc sumnz sumz test testb testbn
  testn testp testpn tjf tjnf tjns tjnz tjs tjv tjz trgint1 trgint2
  trgint3 waitatn waitcnt waitct1 waitct2 waitct3 waitfbw waitint waitpat
  waitpeq waitpne waitqmt waitse1 waitse2 waitse3 waitse4 waitvid waitx
  waitxfi waitxmt waitxrl waitxro wfbyte wflong wfword wmlong wrbyte wrc
  wrfast wrlong wrlut wrnc wrnz wrpin wrword wrz wxpin wypin xcont xinit
  xor xoro32 xstop xzero zerox modc modz modcz clkset hubop jmpret
`);

const directives = words(`
  org orgh orgf res fit long word byte alignl alignw file dat con var obj
  pub pri end if else elseif ifnot ifdef ifndef endif include define
  global segment section text data bss align equ set
`);

const conditions = words(`
  if_always if_never if_e if_ne if_z if_nz if_c if_nc if_a if_b if_ae if_be
  if_nc_and_nz if_nc_and_z if_c_and_nz if_c_and_z if_nz_and_nc if_z_and_nc
  if_nz_and_c if_z_and_c if_nc_or_nz if_nc_or_z if_c_or_nz if_c_or_z
  if_nz_or_nc if_z_or_nc if_nz_or_c if_z_or_c if_z_eq_c if_z_ne_c
  if_c_eq_z if_c_ne_z if_00 if_01 if_10 if_11 if_x0 if_x1 if_0x if_1x
  if_not_00 if_not_01 if_not_10 if_not_11 if_same if_diff if_ge if_gt if_le
  if_lt _ret_
`);

const effects = words("wc wz wcz nr wr andc andz orc orz xorc xorz");

const registers = words(`
  par cnt ina inb outa outb dira dirb ctra ctrb frqa frqb phsa phsb vcfg
  vscl ijmp3 iret3 ijmp2 iret2 ijmp1 iret1 pa pb ptra ptrb
`);

export const pasm = {
  name: "pasm",
  startState() {
    return { comment: 0 };
  },
  token(stream, state) {
    // block comments { ... } and {{ ... }} (may span lines)
    if (state.comment > 0) {
      while (!stream.eol()) {
        if (stream.match("}}") && state.comment === 2) { state.comment = 0; return "comment"; }
        if (stream.peek() === "}" && state.comment === 1) {
          stream.next(); state.comment = 0; return "comment";
        }
        stream.next();
      }
      return "comment";
    }
    if (stream.eatSpace()) return null;
    if (stream.match("{{")) { state.comment = 2; return "comment"; }
    if (stream.peek() === "{") { stream.next(); state.comment = 1; return "comment"; }
    const ch = stream.peek();
    if (ch === "'" || ch === ";" || stream.match("//", false)) {
      stream.skipToEnd();
      return "comment";
    }
    if (ch === '"') {
      stream.next();
      while (!stream.eol()) { if (stream.next() === '"') break; }
      return "string";
    }
    if (stream.match(/^\$[0-9a-fA-F_]+/) || stream.match(/^%%[0-3_]+/) ||
        stream.match(/^%[01_]+/) || stream.match(/^0x[0-9a-fA-F]+/) ||
        stream.match(/^[0-9][0-9_]*(\.[0-9]+)?/)) {
      return "number";
    }
    if (ch === "#" && stream.match(/^#\s*(include|define|ifdef|ifndef|if|else|elseif|endif|undef)\b/i)) {
      return "meta";
    }
    const sol = stream.sol();
    const m = stream.match(/^[.:@]?[A-Za-z_][A-Za-z0-9_.]*/);
    if (m) {
      const w = m[0].toLowerCase();
      if (conditions.has(w)) return "keyword";
      if (instructions.has(w)) return "keyword";
      if (directives.has(w)) return "definitionKeyword";
      if (effects.has(w)) return "modifier";
      if (registers.has(w)) return "variableName.special";
      if (sol) return "labelName";
      return "variableName";
    }
    stream.next();
    return "operator";
  },
  languageData: {
    commentTokens: { line: "'" },
  },
};
