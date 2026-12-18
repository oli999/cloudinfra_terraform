exports.handler = async (event) => {
    const mem = {num:1, name:"kim", addr:"seoul"};
    const response = {
        statusCode: 200,
        body: JSON.stringify(mem),
    };
    return response;
};
