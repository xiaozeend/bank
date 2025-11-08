// SPDX-License-Identifier: LGPL-3.0-only
pragma solidity >=0.8.0;

interface IERC20 {
    function balanceOf(address account) external view returns (uint256);
    function transfer(address recipient, uint256 amount) external returns (bool);
}

contract Bank  {
    mapping (address => uint8) private _owner;
    mapping (uint256 => address) private _owner_indexed;
    mapping (address => bool) private _vote_owner;

    uint256 private  _owner_count=0;

    //当前正在投票的事项
    //1 添加新投票权用户地址
    //2 删除投票权用户地址
    //3 提现
    //4 成为独裁者
    uint256 public _now_vote_type;


    uint256 public _votes_all_number;
    uint256 public  _vote_count=0;
    uint256 private _vote_time=1 days;//普通投票等待时间，超时取消

    uint256 private _dictator_time=90 days;//如果超过这个时间没有其他投票用户否决，那么他成为独裁者，可以一票通过所有,任何其他投票都会驳回独裁请求
    uint256 public  _dictator_clock=0;
    address public _dictator_address;//独裁用户地址


    uint256 public  _vote_number=0;
    uint256 private _vote_start_time;
    uint256 private  _votes_to_pass_number=1;//投票通过数量，总票数减去这个值，如果只有一个人有投票权那么直接通过，如果有两个人那么都需要投票通过。
    uint256 private  _votes_to_fail_number=1;//投票否决数量，大于等于这个值即否决

    uint256 private  _votes_to_pass;
    uint256 private  _votes_to_fail;

    uint256 public _vote_Amount=0;//投票的金额
    address public _vote_Address=address(0);//投票的地址
    address public _vote_Token_Address=address(0);//投票的地址

    bool public _vote_owner_Status=false;//投票的状态


    event EditOwner(address indexed Owner, bool indexed newOwner);

    event CreateVote(uint256 indexed VoteNumber, address indexed CreateAddress, uint256 indexed VoteType);

    event ToVote(uint256 indexed VoteNumber,address indexed VoteAddress, bool indexed Vote);

    event VoteWithdraw(uint256 indexed VoteNumber, address indexed ToAddress,address indexed TokenAddress, uint256 VoteAmount);

    event NewDictator(address indexed dictator);



    constructor ()  {
        address msgSender = msg.sender;
        _owner[msgSender]=2;
        _owner_indexed[_owner_count]=msgSender;
        emit EditOwner(msgSender, true);
        _owner_count++;
        _votes_all_number++;
    }

    modifier onlyOwner() {
        require(_owner[msg.sender] == 2, "Ownable: no voting rights");
        _;
    }

    function owner() public view returns (address[] memory) {
        address[] memory owner_address = new address[](_owner_count);

        for (uint256 i = 0; i < _owner_count; i++) {
            uint8 _owner_info=_owner[_owner_indexed[i]];
            if (_owner_info==2){
                owner_address[i]=address(_owner_indexed[i]);
            }
        }
        return owner_address;
    }


    function resetVote() private {
        _now_vote_type=0;//当前正在投票的项目，重置归零
        _votes_to_pass=0;//已经投同意的票数归零
        _votes_to_fail=0;//已经投反对的票数归零
        // _vote_start_time=0;//投票创建时间归零
        _vote_Amount=0;//投票的金额
        _vote_Address=address(0);//投票的地址
        _vote_Token_Address=address(0);//投票的地址
        _vote_owner_Status=false;//投票的状态

        address[] memory _all_owner = owner();//获取全部投票人
        for (uint256 i = 0; i < _all_owner.length; i++) {//给全部投票人的已投票重置为未投票
             _vote_owner[_all_owner[i]]=false;
        }

    }

    function statusVote() private view returns (bool) {
        if (msg.sender==_dictator_address||_votes_all_number==1){//如果有独裁者或者只有一个人有投票权 直接通过
            return true;
        }
        //判断需要几票通过，如果有两个人那么都需要投票通过。更多则需要总票数减去_votes_to_pass_number得到需要通过的票数
        uint256 votes_to_pass_number=_votes_all_number==2?2:_votes_all_number-_votes_to_pass_number;

        if (_votes_to_pass>=votes_to_pass_number){
            return true;
        }
        return false;
    }



    function checkOtherVote(uint256 now_vote) private    {
        if (_dictator_clock!=0){
            _dictator_clock=0;//取消独裁者倒计时
            _vote_Address=address(0);
        }

        if (block.timestamp>_vote_start_time+_vote_time //如果投票过期就取消投票
        && _now_vote_type!=0//且当前已经有投票事项的情况下
        ){
            resetVote();
        }
        require(_now_vote_type==0||_now_vote_type==now_vote,"Vote: voting on other matters");
        if (_now_vote_type==0){//如果当前没有其他投票，创建投票
            _now_vote_type=now_vote;
            _vote_start_time=block.timestamp;

            _vote_number++;
            emit CreateVote(_vote_number,msg.sender,now_vote);
        }
        
    }
    

    function toVote() private {
        require(_vote_owner[msg.sender]==false,"Vote: already voted");//判断是否已经投票过
        _vote_owner[msg.sender]=true;//标记已投票
        _votes_to_pass++;//通过票数
    }

    function addOwner(address newOwner) public onlyOwner {
        require(newOwner != address(0), "Ownable: new owner is the zero address");
        require(_owner[newOwner]!=2, "Ownable: already owner");

        checkOtherVote(1);


        if (_vote_Address==address(0)){//投票创建，初始化投票信息
            _vote_Address=newOwner;
            toVote();
        }
        else {//已经创建投票之后
            require(_vote_Address==newOwner,"Vote: voting on other matters!");
            toVote();
        }
        if (statusVote()){

            if(_owner[_vote_Address]==uint8(0)){

                _owner_indexed[_owner_count]=_vote_Address;
                _owner_count++;

            }
            _owner[_vote_Address]=2;
            emit EditOwner(_vote_Address, true);
            _votes_all_number++;
            resetVote();

        }

    }

    

    function removeOwner(address oldOwner) public onlyOwner {
        checkOtherVote(2);
        require(oldOwner != address(0), "Ownable: old owner is the zero address");
        require(_owner[oldOwner]==2, "Ownable: not owner");

        if (_vote_Address==address(0)){//投票创建，初始化投票信息
            _vote_Address=oldOwner;
            toVote();
        }
        else {//已经创建投票之后
            require(_vote_Address==oldOwner,"Vote: voting on other matters!");
            toVote();
        }
        if (statusVote()){
            _owner[_vote_Address]=1;
            emit EditOwner(_vote_Address, false);
            _votes_all_number--;
            resetVote();

        }
        emit EditOwner(oldOwner, false);
    }

    function withdraw(address tokenAddress,address toAddress,uint256 amount) public onlyOwner {
        checkOtherVote(3);
        if (_vote_Address==address(0)&&_vote_Token_Address==address(0)){//投票创建，初始化投票信息
            _vote_Address=toAddress;
            _vote_Token_Address=tokenAddress;
            _vote_Amount=amount;
            emit VoteWithdraw(_vote_number,toAddress,tokenAddress,_vote_Amount);
            toVote();
        }
        else {
            require(_vote_Token_Address==tokenAddress,"Vote: voting on other withdraw tokenAddress");
            require(_vote_Address==toAddress,"Vote: voting on other withdraw toAddress");
            require(_vote_Amount==amount,"Vote: voting on other withdraw amount");
            toVote();
        }
        if (statusVote()){
            uint256 Amount=amount==0?IERC20(tokenAddress).balanceOf(address(this)):amount;//如果传入的金额为0则默认全部对应代币
            IERC20(_vote_Token_Address).transfer(_vote_Address, Amount);
            resetVote();
        }

    }

    function beDictator()   public onlyOwner {
        if (_dictator_clock==0){
            _dictator_clock=block.timestamp+_dictator_time;
            _vote_Address=msg.sender;
        }
        if (block.timestamp>_dictator_clock){
            _dictator_address=_vote_Address;
            emit NewDictator(_dictator_address);
        }
    }
    function voteAgainst()  public onlyOwner{

        require(_vote_owner[msg.sender]==false,"Vote: already voted");//判断是否已经投票过
        _vote_owner[msg.sender]=true;//标记已投票
        _votes_to_fail++;//反对票数
        if (_votes_to_fail>=_votes_to_fail_number){//如果投反对票的人够多
            resetVote();
        }

    }







}



