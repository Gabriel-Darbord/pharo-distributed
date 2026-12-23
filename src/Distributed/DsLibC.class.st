"
I am the few functions of the C library that start, watch and end processes on macOS and Linux.

	DsLibC uniqueInstance isRunning: Smalltalk vm getSystemAttribute
"
Class {
	#name : 'DsLibC',
	#superclass : 'FFILibrary',
	#category : 'Distributed-Images',
	#package : 'Distributed',
	#tag : 'Images'
}

{ #category : 'files' }
DsLibC >> chmod: aPath mode: mode [

	^ self ffiCall: #( int chmod #( String aPath #, uint mode ) )
]

{ #category : 'files' }
DsLibC >> fcntl: descriptor command: command argument: argument [
	"The function takes a variable number of arguments, which some platforms pass in another way."

	^ self ffiCall: #( int fcntl #( int descriptor #, int command #, int argument ) ) fixedArgumentCount: 2
]

{ #category : 'processes' }
DsLibC >> isRunning: pid [
	"Signal 0 is not sent: the function only says whether the process is there."

	^ (self kill: pid signal: 0) = 0
]

{ #category : 'files' }
DsLibC >> keepOpenFilesFromChildren [
	"Make every file and socket this process has open close itself in the processes it starts, except the standard ones. A child that kept a socket would keep the connection open after this process has closed it, or has died."

	| getFlags setFlags closeInChildren |
	getFlags := 1.
	setFlags := 2.
	closeInChildren := 1.
	3 to: 1023 do: [ :descriptor |
			(self fcntl: descriptor command: getFlags argument: 0) = 0 ifTrue: [
				self fcntl: descriptor command: setFlags argument: closeInChildren ] ]
]

{ #category : 'processes' }
DsLibC >> kill: pid [

	^ self kill: pid signal: 9
]

{ #category : 'processes' }
DsLibC >> kill: pid signal: signal [

	^ self ffiCall: #( int kill #( int pid , int signal ) )
]

{ #category : 'accessing - platform' }
DsLibC >> macLibraryName [

	^ 'libSystem.dylib'
]

{ #category : 'files' }
DsLibC >> makePrivate: aFileReference [
	"Let only the user of this process read, write or enter the directory."

	(self chmod: aFileReference fullName mode: 8r700) = 0 ifFalse: [
		DsError signal: 'Cannot make ' , aFileReference fullName , ' private' ]
]

{ #category : 'processes' }
DsLibC >> processId [

	^ self ffiCall: #( int getpid #( ) )
]

{ #category : 'accessing - platform' }
DsLibC >> unixLibraryName [

	^ 'libc.so.6'
]
