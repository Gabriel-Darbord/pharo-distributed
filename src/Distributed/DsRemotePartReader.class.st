"
I read the chunks of a DsPart whose file is in the storage of another worker, through the DsDataFetcher of the run.
"
Class {
	#name : 'DsRemotePartReader',
	#superclass : 'DsPartReader',
	#category : 'Distributed-Machines',
	#package : 'Distributed',
	#tag : 'Machines'
}

{ #category : 'private' }
DsRemotePartReader >> bytesFrom: position size: size [

	^ (run read: part from: position size: size) ifNil: [ self signalMissing ]
]

{ #category : 'private' }
DsRemotePartReader >> signalMissing [
	"When no worker of the storage answers, all that is in it is lost."

	DsMissingData new
		storage: part storage path: ((run canReach: part storage) ifTrue: [ part path ]);
		signal
]
