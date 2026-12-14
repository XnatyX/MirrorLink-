
const WebSocket = require('ws');

const server = new WebSocket.Server({
  host: '127.0.0.1',
  port: 8080
});

const rooms = new Map();

console.log('================================');
console.log('       MIRRORLINK SERVER');
console.log('================================');
console.log('Servidor iniciado na porta 8080');
console.log('Aguardando dispositivos...\n');

server.on('connection', (socket) => {
  let currentRoom = null;
  let currentRole = null;

  console.log('Novo dispositivo conectado.');

  socket.on('message', (rawMessage) => {
    try {
      const message = JSON.parse(rawMessage.toString());

      if (message.type === 'join') {
        const { code, role } = message;

        if (
          typeof code !== 'string' ||
          !/^[A-Z0-9]{8}$/.test(code) ||
          !['desktop', 'android'].includes(role)
        ) {
          socket.send(JSON.stringify({
            type: 'error',
            message: 'Código ou dispositivo inválido.'
          }));
          return;
        }

        if (currentRoom) {
          socket.send(JSON.stringify({
            type: 'error',
            message: 'Dispositivo já está em uma sala.'
          }));
          return;
        }

        if (!rooms.has(code)) {
          rooms.set(code, new Map());
        }

        const room = rooms.get(code);

        if (room.has(role)) {
          socket.send(JSON.stringify({
            type: 'error',
            message: 'Já existe um dispositivo desse tipo.'
          }));
          return;
        }

        room.set(role, socket);
        currentRoom = code;
        currentRole = role;

        socket.send(JSON.stringify({
          type: 'joined',
          code,
          role
        }));

        console.log(`${role} entrou na sala ${code}`);

        const otherRole =
          role === 'desktop' ? 'android' : 'desktop';

        const otherDevice = room.get(otherRole);

        if (otherDevice) {
          otherDevice.send(JSON.stringify({
            type: 'peer_joined',
            role
          }));

          socket.send(JSON.stringify({
            type: 'peer_joined',
            role: otherRole
          }));

          console.log(`Sala ${code}: dois dispositivos conectados.`);
        }

        return;
      }

      if (!currentRoom || !currentRole) {
        socket.send(JSON.stringify({
          type: 'error',
          message: 'Entre em uma sala primeiro.'
        }));
        return;
      }

      const room = rooms.get(currentRoom);

      if (!room) return;

      const otherRole =
        currentRole === 'desktop' ? 'android' : 'desktop';

      const otherDevice = room.get(otherRole);

      if (otherDevice && otherDevice.readyState === WebSocket.OPEN) {
        otherDevice.send(JSON.stringify({
          ...message,
          from: currentRole
        }));
      }
    } catch (error) {
      console.error('Mensagem inválida:', error.message);
    }
  });

  socket.on('close', () => {
    if (!currentRoom || !currentRole) return;

    const room = rooms.get(currentRoom);

    if (room) {
      room.delete(currentRole);

      for (const peer of room.values()) {
        if (peer.readyState === WebSocket.OPEN) {
          peer.send(JSON.stringify({
            type: 'peer_left'
          }));
        }
      }

      if (room.size === 0) {
        rooms.delete(currentRoom);
      }
    }

    console.log(`${currentRole} desconectado.`);
  });
});
